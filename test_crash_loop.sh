#!/bin/bash

# Test loop: Kill, start, type, check for crash, repeat

MAX_ITERATIONS=20
SUCCESS_COUNT=0
CRASH_COUNT=0

echo "🔄 Running crash reproduction loop (max $MAX_ITERATIONS iterations)"
echo ""

for i in $(seq 1 $MAX_ITERATIONS); do
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Iteration $i/$MAX_ITERATIONS"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Kill ZAPLR
    pkill -9 ZAPLR 2>/dev/null
    sleep 0.5

    # Start ZAPLR
    echo "▶  Starting ZAPLR..."
    open -a ZAPLR
    sleep 2

    # Check if started
    if ! pgrep -q ZAPLR; then
        echo "❌ Failed to start ZAPLR"
        break
    fi

    APP_PID=$(pgrep ZAPLR)
    echo "✅ ZAPLR running (PID: $APP_PID)"

    # Note crash count before
    CRASH_COUNT_BEFORE=$(ls ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | wc -l | tr -d ' ')

    # Trigger overlay and type
    echo "⌨  Simulating typing..."
    osascript <<'EOF' 2>&1 | head -3
try
    tell application "System Events"
        -- Trigger hotkey
        key code 3 using {command down, option down, control down, shift down}
        delay 2

        -- Type characters
        keystroke "test"
        delay 0.2
        keystroke "crash"
        delay 0.2
        keystroke "abc123"
        delay 0.5
    end tell
    return "OK"
on error errMsg
    return "Error: " & errMsg
end try
EOF

    # Wait a bit
    sleep 1

    # Check if still running
    if pgrep -q ZAPLR; then
        echo "✅ ZAPLR still running after typing"
        SUCCESS_COUNT=$((SUCCESS_COUNT + 1))

        # Check for new crashes
        CRASH_COUNT_AFTER=$(ls ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | wc -l | tr -d ' ')
        if [ "$CRASH_COUNT_AFTER" -gt "$CRASH_COUNT_BEFORE" ]; then
            echo "⚠️  New crash report detected (but app still running)"
            CRASH_COUNT=$((CRASH_COUNT + 1))
            LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
            echo "   Latest: $LATEST_CRASH"
        fi
    else
        echo "❌ ZAPLR crashed!"
        CRASH_COUNT=$((CRASH_COUNT + 1))

        sleep 1
        LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
        if [ -n "$LATEST_CRASH" ]; then
            echo "   Crash report: $LATEST_CRASH"
        fi
    fi

    echo ""
done

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "RESULTS:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Successful runs: $SUCCESS_COUNT"
echo "❌ Crashes: $CRASH_COUNT"

if [ $CRASH_COUNT -eq 0 ]; then
    echo ""
    echo "🎉 No crashes detected!"
    exit 0
else
    echo ""
    echo "💥 Crashes detected. Latest crash report:"
    LATEST_CRASH=$(ls -t ~/Library/Logs/DiagnosticReports/ZAPLR-*.ips 2>/dev/null | head -1)
    if [ -n "$LATEST_CRASH" ]; then
        echo "   $LATEST_CRASH"
        echo ""
        echo "Stack trace (main thread):"
        cat "$LATEST_CRASH" | jq -r '.threads[0].frames[0:10][] | "  \(.symbol // "unknown") at \(.sourceFile // ""):\(.sourceLine // "")"' 2>/dev/null || echo "   (could not parse)"
    fi
    exit 1
fi
