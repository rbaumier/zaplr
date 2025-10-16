#!/bin/bash
set -e

echo "🔨 Building EKLR..."
xcodebuild -scheme EKLR -configuration Debug -derivedDataPath build clean build 2>&1 | tail -10

echo "📦 Deploying to /Applications (preserving permissions)..."
# Use rsync to preserve app signature and permissions
rsync -a --delete build/Build/Products/Debug/EKLR.app/ /Applications/EKLR.app/

echo "🔄 Restarting EKLR..."
osascript -e 'tell application "EKLR" to quit' 2>/dev/null || true
sleep 1
open -a EKLR
sleep 2

echo "✅ Build complete! EKLR is running."
echo "   - Accessibility permissions preserved via rsync"
echo "   - Use Cmd+Alt+Ctrl+Shift+F to test"
