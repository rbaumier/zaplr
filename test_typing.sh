#!/bin/bash

# Script to test ZAPLR by simulating typing in the search field

echo "🧪 Starting ZAPLR crash reproduction test..."

# Kill any existing ZAPLR instance
pkill -9 ZAPLR 2>/dev/null
sleep 1

# Clear old crash reports
echo "📋 Clearing old crash reports..."
rm -f ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips

# Clear debug log
echo "" > /tmp/zaplr-debug.log

# Start ZAPLR
echo "🚀 Starting ZAPLR..."
open -a ZAPLR
sleep 2

# Check if app started
if ! pgrep -q ZAPLR; then
    echo "❌ ZAPLR failed to start"
    exit 1
fi

echo "✅ ZAPLR started (PID: $(pgrep ZAPLR))"

# Simulate the hotkey (Cmd+Alt+Ctrl+Shift+F)
echo "🎯 Simulating hotkey press (Cmd+Alt+Ctrl+Shift+F)..."
osascript <<'EOF'
tell application "System Events"
    -- Focus on Finder to have a target app
    tell process "Finder"
        set frontmost to true
    end tell
    delay 0.5

    -- Press the hotkey: Cmd+Alt+Ctrl+Shift+F
    key code 3 using {command down, option down, control down, shift down}
    delay 1

    -- Type some characters in the search field
    keystroke "test"
    delay 0.5
    keystroke "ing"
    delay 0.5
    keystroke " crash"
end tell
EOF

APPLESCRIPT_EXIT=$?

if [ $APPLESCRIPT_EXIT -ne 0 ]; then
    echo "⚠️  AppleScript failed (exit code: $APPLESCRIPT_EXIT)"
fi

# Wait a bit to see if crash occurs
echo "⏳ Waiting 3 seconds to see if crash occurs..."
sleep 3

# Check if app is still running
if pgrep -q ZAPLR; then
    echo "✅ ZAPLR still running after typing test"

    # Check debug log
    echo ""
    echo "📋 Debug log output:"
    tail -20 /tmp/zaplr-debug.log

    # Check for crash reports
    LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
    if [ -n "$LATEST_CRASH" ]; then
        echo ""
        echo "⚠️  Crash report found: $LATEST_CRASH"
        echo "Crash occurred at: $(stat -f "%Sm" -t "%Y-%m-%d %H:%M:%S" "$LATEST_CRASH")"
        exit 1
    else
        echo ""
        echo "✅ No crash reports found"
        exit 0
    fi
else
    echo "❌ ZAPLR crashed!"

    # Look for crash report
    sleep 2
    LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
    if [ -n "$LATEST_CRASH" ]; then
        echo "📋 Latest crash report: $LATEST_CRASH"
        echo "Crash time: $(stat -f "%Sm" -t "%Y-%m-%d %H:%M:%S" "$LATEST_CRASH")"
    fi
    exit 1
fi
