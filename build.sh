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
