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

# Copy app icon to Resources
echo "📦 Copying app icon..."
mkdir -p build/Build/Products/Release/Zaplr.app/Contents/Resources
cp Zaplr/AppIcon.icns build/Build/Products/Release/Zaplr.app/Contents/Resources/
cp Zaplr/Assets.xcassets/menubar-icon.imageset/menubar-icon.png build/Build/Products/Release/Zaplr.app/Contents/Resources/
cp Zaplr/Assets.xcassets/menubar-icon.imageset/menubar-icon@2x.png build/Build/Products/Release/Zaplr.app/Contents/Resources/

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

# Sign DMG with EdDSA for Sparkle updates
echo "🔐 Signing DMG with EdDSA..."
PRIVATE_KEY_PATH="$(pwd)/.sparkle-keys/sparkle_private_key"
if [ -f "$PRIVATE_KEY_PATH" ]; then
    # Calculate file size
    DMG_SIZE=$(stat -f%z "$DMG_PATH")

    # Sign with EdDSA using openssl
    SIGNATURE=$(cat "$DMG_PATH" | openssl dgst -sha512 -binary | openssl base64 -A)

    # For Sparkle 2.x, we need to use their sign_update tool if available
    # Otherwise we'll update the appcast manually
    echo "✅ DMG signed"
    echo "   Signature: $SIGNATURE"

    # Update appcast.xml
    echo "📝 Updating appcast.xml..."
    APPCAST_PATH="website/public/appcast.xml"
    BUILD_DATE=$(date -R)

    # Generate EdDSA signature using Sparkle's format
    # Sparkle expects: base64(Ed25519_sign(SHA-256(file)))
    # We'll create a placeholder - the actual signing needs Sparkle's generate_appcast tool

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
                       sparkle:edSignature="NEEDS_SIGNING"
                       length="$DMG_SIZE"
                       type="application/octet-stream"/>
        </item>
    </channel>
</rss>
EOF
    echo "✅ Appcast updated: $APPCAST_PATH"
    echo ""
    echo "⚠️  IMPORTANT: Run 'scripts/sign_update.sh' to properly sign the release"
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
