#!/bin/bash

# Script v2: More direct testing approach

echo "🧪 Starting ZAPLR crash reproduction test v2..."

# Kill any existing ZAPLR instance
pkill -9 ZAPLR 2>/dev/null
sleep 1

# Clear old crash reports from last 5 minutes
echo "📋 Noting current crash reports..."
CRASH_COUNT_BEFORE=$(ls ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | wc -l)

# Clear debug log
echo "" > /tmp/zaplr-debug.log

# Start ZAPLR
echo "🚀 Starting ZAPLR..."
open -a ZAPLR
sleep 3

# Check if app started
if ! pgrep -q ZAPLR; then
    echo "❌ ZAPLR failed to start"
    exit 1
fi

APP_PID=$(pgrep ZAPLR)
echo "✅ ZAPLR started (PID: $APP_PID)"

# Try to trigger the overlay via AppleScript with better error handling
echo "🎯 Attempting to trigger overlay..."
osascript <<'EOF' 2>&1
try
    -- Activate ZAPLR first
    tell application "ZAPLR" to activate
    delay 0.5

    tell application "System Events"
        tell process "ZAPLR"
            -- Try to find and click on the menu bar item
            try
                click menu bar item 1 of menu bar 2
                delay 0.3
            end try
        end tell

        -- Now try the hotkey
        delay 0.5
        key code 3 using {command down, option down, control down, shift down}
        delay 1.5

        -- Try typing
        keystroke "test"
        delay 0.3
        keystroke "abc"
        delay 0.3
        keystroke "123"
        delay 0.3
    end tell

    return "Success"
on error errMsg
    return "Error: " & errMsg
end try
EOF

echo ""
echo "⏳ Waiting 5 seconds for potential crash..."
for i in {5..1}; do
    if ! pgrep -q ZAPLR; then
        echo "❌ ZAPLR crashed during countdown!"
        break
    fi
    echo "   $i..."
    sleep 1
done

echo ""

# Check if app is still running
if pgrep -q ZAPLR; then
    echo "✅ ZAPLR still running (PID: $(pgrep ZAPLR))"

    # Check debug log
    echo ""
    echo "📋 Debug log (last 30 lines):"
    tail -30 /tmp/zaplr-debug.log

    # Check for new crash reports
    CRASH_COUNT_AFTER=$(ls ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | wc -l)
    if [ $CRASH_COUNT_AFTER -gt $CRASH_COUNT_BEFORE ]; then
        echo ""
        echo "⚠️  New crash report(s) detected!"
        LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
        echo "Latest: $LATEST_CRASH"
        exit 1
    else
        echo ""
        echo "✅ No new crash reports"
        exit 0
    fi
else
    echo "❌ ZAPLR process not found (crashed)"

    # Look for crash report
    sleep 2
    LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
    if [ -n "$LATEST_CRASH" ]; then
        echo ""
        echo "📋 Latest crash report: $LATEST_CRASH"
        CRASH_TIME=$(stat -f "%Sm" -t "%Y-%m-%d %H:%M:%S" "$LATEST_CRASH")
        echo "Crash time: $CRASH_TIME"

        # Show exception info
        echo ""
        echo "Exception info:"
        cat "$LATEST_CRASH" | grep -A 2 '"exception"'
    fi
    exit 1
fi
