#!/bin/bash
set -e

echo "🔨 Building Zaplr..."
xcodebuild -scheme ZAPLR -configuration Debug -derivedDataPath build clean build 2>&1 | tail -10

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
