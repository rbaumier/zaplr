#!/bin/bash
set -e

# Build Rust extractor
echo "🦀 Building Rust extractor..."
cd rust-extractor && cargo build --release && cd ..

# Copy dylib to where Xcode can find it
mkdir -p Zaplr/Frameworks
cp rust-extractor/target/release/libzaplr_ax.dylib Zaplr/Frameworks/

echo "🔨 Building Zaplr..."
xcodebuild -scheme Zaplr -configuration Debug -derivedDataPath build clean build 2>&1 | tail -10

# Copy dylib to app bundle Frameworks folder before deployment
echo "📦 Copying dylib to app bundle..."
mkdir -p build/Build/Products/Debug/Zaplr.app/Contents/Frameworks
cp Zaplr/Frameworks/libzaplr_ax.dylib build/Build/Products/Debug/Zaplr.app/Contents/Frameworks/

# Copy app icon to Resources
echo "📦 Copying app icon..."
mkdir -p build/Build/Products/Debug/Zaplr.app/Contents/Resources
cp Zaplr/AppIcon.icns build/Build/Products/Debug/Zaplr.app/Contents/Resources/
cp Zaplr/Assets.xcassets/menubar-icon.imageset/menubar-icon.png build/Build/Products/Debug/Zaplr.app/Contents/Resources/
cp Zaplr/Assets.xcassets/menubar-icon.imageset/menubar-icon@2x.png build/Build/Products/Debug/Zaplr.app/Contents/Resources/

echo "📦 Deploying to /Applications (preserving permissions)..."
# Use rsync to preserve app signature and permissions
rsync -a --delete build/Build/Products/Debug/Zaplr.app/ /Applications/Zaplr.app/

echo "🔄 Restarting Zaplr..."
osascript -e 'tell application "Zaplr" to quit' 2>/dev/null || true
killall Zaplr || true

sleep 1
open /Applications/Zaplr.app
sleep 2

echo "✅ Build complete! Zaplr is running."
echo "   - Accessibility permissions preserved via rsync"
echo "   - Use Cmd+Alt+Ctrl+Shift+F to test"
