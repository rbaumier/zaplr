#!/bin/bash

# Script to reset accessibility permissions for Zaplr after a new build
# This is needed because ad-hoc code signing changes the app signature each time

APP_PATH="${1:-build/Build/Products/Debug/ZAPLR.app}"
BUNDLE_ID="com.rbaumier.ZAPLR"

echo "🔄 Resetting accessibility permissions for Zaplr..."

# Kill the app if running
pkill -x ZAPLR 2>/dev/null

# Remove old TCC database entries for this bundle ID
echo "📝 Removing old accessibility permissions..."
tccutil reset Accessibility "$BUNDLE_ID" 2>/dev/null || true

# Try to add the new app signature to TCC database
# Note: This might require Full Disk Access or SIP disabled in development
echo "✅ Adding new accessibility permission..."
# Unfortunately, we can't programmatically add TCC permissions without Full Disk Access
# The user will need to manually grant permission once per build

echo ""
echo "⚠️  You need to:"
echo "   1. Open System Settings > Privacy & Security > Accessibility"
echo "   2. Remove old Zaplr entries if any"
echo "   3. Click '+' and add: $APP_PATH"
echo "   4. Or just run the app and grant permission when prompted"
echo ""
echo "💡 Alternative: Use a stable code signing identity to avoid this"

# Open the app
if [ -d "$APP_PATH" ]; then
    echo "🚀 Launching Zaplr..."
    open "$APP_PATH"
else
    echo "❌ App not found at: $APP_PATH"
    exit 1
fi
