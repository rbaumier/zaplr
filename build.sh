#!/bin/bash
set -e

# Build Rust extractor
echo "🦀 Building Rust extractor..."
cd rust-extractor && cargo build --release && cd ..

# Copy dylib to where Xcode can find it
mkdir -p ZAPLR/Frameworks
cp rust-extractor/target/release/libzaplr_ax.dylib ZAPLR/Frameworks/

echo "🔨 Building Zaplr..."
xcodebuild -scheme ZAPLR -configuration Debug -derivedDataPath build clean build 2>&1 | tail -10

# Copy dylib to app bundle Frameworks folder before deployment
echo "📦 Copying dylib to app bundle..."
mkdir -p build/Build/Products/Debug/ZAPLR.app/Contents/Frameworks
cp ZAPLR/Frameworks/libzaplr_ax.dylib build/Build/Products/Debug/ZAPLR.app/Contents/Frameworks/

echo "📦 Deploying to /Applications (preserving permissions)..."
# Use rsync to preserve app signature and permissions
rsync -a --delete build/Build/Products/Debug/ZAPLR.app/ /Applications/ZAPLR.app/

echo "🔄 Restarting Zaplr..."
osascript -e 'tell application "ZAPLR" to quit' 2>/dev/null || true
sleep 1
open -a ZAPLR
sleep 2

echo "✅ Build complete! Zaplr is running."
echo "   - Accessibility permissions preserved via rsync"
echo "   - Use Cmd+Alt+Ctrl+Shift+F to test"
