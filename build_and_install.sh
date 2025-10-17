#!/bin/bash

# Build and install ZAPLR to /Applications
# This script builds the app, copies it to /Applications, and restarts it

set -e  # Exit on error

echo "🔨 Building ZAPLR..."
xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR -configuration Debug clean build

echo "🛑 Stopping existing ZAPLR..."
killall ZAPLR 2>/dev/null || true

echo "📦 Installing to /Applications..."
rm -rf /Applications/ZAPLR.app
cp -r ~/Library/Developer/Xcode/DerivedData/ZAPLR-*/Build/Products/Debug/ZAPLR.app /Applications/

echo "🚀 Starting ZAPLR..."
open /Applications/ZAPLR.app

echo "✅ Done! ZAPLR has been installed and started."
