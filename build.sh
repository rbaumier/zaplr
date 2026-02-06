#!/bin/bash
set -e

# Build Rust library (extractor + state machine)
echo "🦀 Building Rust library..."
cd Zaplr/rust && cargo build --release && cd ../..

# Copy dylib and static lib to where Xcode can find them
mkdir -p Zaplr/Frameworks
cp Zaplr/rust/target/release/libzaplr.dylib Zaplr/Frameworks/
cp Zaplr/rust/target/release/libzaplr.a Zaplr/Frameworks/

echo "🔨 Building Zaplr (Release)..."
xcodebuild -scheme Zaplr -configuration Release -derivedDataPath build clean build 2>&1 | tail -10

# Copy dylib to app bundle Frameworks folder
echo "📦 Copying dylib to app bundle..."
mkdir -p build/Build/Products/Release/Zaplr.app/Contents/Frameworks
cp Zaplr/Frameworks/libzaplr.dylib build/Build/Products/Release/Zaplr.app/Contents/Frameworks/

# Fix dylib install_name
echo "🔧 Fixing dylib install_name..."
install_name_tool -id @rpath/libzaplr.dylib build/Build/Products/Release/Zaplr.app/Contents/Frameworks/libzaplr.dylib
install_name_tool -change "$(otool -L build/Build/Products/Release/Zaplr.app/Contents/MacOS/Zaplr | grep libzaplr | awk '{print $1}')" @rpath/libzaplr.dylib build/Build/Products/Release/Zaplr.app/Contents/MacOS/Zaplr

# Copy app icon to Resources
echo "📦 Copying app icon..."
mkdir -p build/Build/Products/Release/Zaplr.app/Contents/Resources
cp Zaplr/AppIcon.icns build/Build/Products/Release/Zaplr.app/Contents/Resources/
cp Zaplr/Assets.xcassets/menubar-icon.imageset/menubar-icon.png build/Build/Products/Release/Zaplr.app/Contents/Resources/
cp Zaplr/Assets.xcassets/menubar-icon.imageset/menubar-icon@2x.png build/Build/Products/Release/Zaplr.app/Contents/Resources/

# Code signing
echo "🔏 Signing app bundle..."
xattr -cr build/Build/Products/Release/Zaplr.app
codesign --force --sign "${CODE_SIGN_IDENTITY:-"Apple Development"}" --options runtime build/Build/Products/Release/Zaplr.app/Contents/Frameworks/libzaplr.dylib
codesign --force --sign "${CODE_SIGN_IDENTITY:-"Apple Development"}" --options runtime build/Build/Products/Release/Zaplr.app

# Get version from Info.plist
VERSION=$(defaults read "$(pwd)/build/Build/Products/Release/Zaplr.app/Contents/Info.plist" CFBundleShortVersionString)
echo "📦 Version: $VERSION"

# Create DMG
echo "💿 Creating DMG..."
mkdir -p website/public/download
DMG_PATH="website/public/download/Zaplr-${VERSION}.dmg"

# Remove existing DMG if it exists
rm -f "$DMG_PATH"

# Create temporary directory for DMG contents
TMP_DMG_DIR=$(mktemp -d)
cp -R build/Build/Products/Release/Zaplr.app "$TMP_DMG_DIR/"

# Create symbolic link to Applications folder
ln -s /Applications "$TMP_DMG_DIR/Applications"

# Create DMG
hdiutil create -volname "Zaplr" \
    -srcfolder "$TMP_DMG_DIR" \
    -ov -format UDZO \
    "$DMG_PATH"

# Clean up temporary directory
rm -rf "$TMP_DMG_DIR"

echo "✅ DMG created: $DMG_PATH"

# Create a generic Zaplr.dmg that points to the latest version
LATEST_DMG_PATH="website/public/download/Zaplr.dmg"
cp "$DMG_PATH" "$LATEST_DMG_PATH"
echo "✅ Latest DMG created: $LATEST_DMG_PATH"

# Notarization (opt-in via NOTARIZE=1)
if [ "${NOTARIZE:-0}" = "1" ]; then
    echo "📋 Submitting for notarization..."
    xcrun notarytool submit "$DMG_PATH" --keychain-profile "Zaplr" --wait
    xcrun stapler staple "$DMG_PATH"
fi

# Sign DMG with EdDSA for Sparkle updates
echo "🔐 Signing DMG with EdDSA..."
PRIVATE_KEY_PATH="$(pwd)/.sparkle-keys/sparkle_private_key"
if [ -f "$PRIVATE_KEY_PATH" ]; then
    # Calculate file size
    DMG_SIZE=$(stat -f%z "$DMG_PATH")

    # Try to find Sparkle's sign_update tool
    SPARKLE_SIGN_TOOL=$(ls $HOME/Library/Developer/Xcode/DerivedData/Zaplr-*/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update 2>/dev/null | head -1 || echo "")

    ED_SIGNATURE=""
    if [ -n "$SPARKLE_SIGN_TOOL" ] && [ -f "$SPARKLE_SIGN_TOOL" ]; then
        echo "Using Sparkle sign_update tool..."
        SIGN_OUTPUT=$("$SPARKLE_SIGN_TOOL" "$DMG_PATH" --ed-key-file "$PRIVATE_KEY_PATH")
        ED_SIGNATURE=$(echo "$SIGN_OUTPUT" | grep -o 'edSignature="[^"]*"' | cut -d'"' -f2)
        SIGN_LENGTH=$(echo "$SIGN_OUTPUT" | grep -o 'length="[^"]*"' | cut -d'"' -f2)
        if [ -n "$SIGN_LENGTH" ]; then
            DMG_SIZE="$SIGN_LENGTH"
        fi
        echo "✅ DMG signed with EdDSA"
    else
        echo "⚠️  Sparkle sign_update tool not found, writing NEEDS_SIGNING placeholder"
        ED_SIGNATURE="NEEDS_SIGNING"
    fi

    # Update appcast.xml
    echo "📝 Updating appcast.xml..."
    APPCAST_PATH="website/public/appcast.xml"
    BUILD_DATE=$(date -R)

    cat > "$APPCAST_PATH" << EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
    <channel>
        <title>Zaplr Updates</title>
        <link>https://zaplr.app/appcast.xml</link>
        <description>Most recent updates to Zaplr</description>
        <language>en</language>
        <item>
            <title>Version $VERSION</title>
            <pubDate>$BUILD_DATE</pubDate>
            <sparkle:version>$VERSION</sparkle:version>
            <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
            <enclosure url="https://zaplr.app/download/Zaplr-${VERSION}.dmg"
                       sparkle:edSignature="$ED_SIGNATURE"
                       length="$DMG_SIZE"
                       type="application/octet-stream"/>
        </item>
    </channel>
</rss>
EOF
    echo "✅ Appcast updated: $APPCAST_PATH"
    if [ "$ED_SIGNATURE" = "NEEDS_SIGNING" ]; then
        echo ""
        echo "⚠️  IMPORTANT: Run 'scripts/sign_update.sh' to properly sign the release"
    fi
else
    echo "⚠️  No private key found at $PRIVATE_KEY_PATH"
    echo "   Run 'scripts/generate_sparkle_keys.sh' to generate keys"
fi

# Deploy to /Applications
echo "📦 Deploying to /Applications (preserving permissions)..."
rsync -a --delete build/Build/Products/Release/Zaplr.app/ /Applications/Zaplr.app/

echo "🔄 Restarting Zaplr..."
osascript -e 'tell application "Zaplr" to quit' 2>/dev/null || true
killall Zaplr || true

sleep 1
open /Applications/Zaplr.app
sleep 2

echo "✅ Build complete!"
echo "   - Versioned DMG: $DMG_PATH"
echo "   - Latest DMG: $LATEST_DMG_PATH"
echo "   - Version: $VERSION"
echo "   - Installed to /Applications"
echo "   - Zaplr is running"
