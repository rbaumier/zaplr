#!/bin/bash
# Script to test ZAPLR with different applications
# This helps investigate empty results issue

echo "🔬 ZAPLR Empty Results Investigation"
echo "======================================"
echo ""
echo "This script will guide you through testing ZAPLR with different applications."
echo "After each test, the script will analyze the logs for that application."
echo ""
echo "Instructions:"
echo "1. When prompted, open/focus the specified application"
echo "2. Press Cmd+Alt+Ctrl+Shift+F to open ZAPLR"
echo "3. Type a search query (or just press Enter to see all elements)"
echo "4. Press ESC to close ZAPLR"
echo "5. Press ENTER in this terminal to continue to next app"
echo ""

LOG_FILE="/tmp/zaplr-debug.log"
RESULTS_FILE="/tmp/zaplr-test-results.txt"

# Clear previous results
echo "🧹 Clearing previous logs and results..."
echo "" > "$LOG_FILE"
echo "ZAPLR Empty Results Investigation - $(date)" > "$RESULTS_FILE"
echo "================================================" >> "$RESULTS_FILE"
echo "" >> "$RESULTS_FILE"

# List of applications to test
APPS=("Safari" "Google Chrome" "Finder" "TextEdit" "Terminal" "Visual Studio Code" "Xcode")

for APP in "${APPS[@]}"; do
    echo ""
    echo "-----------------------------------"
    echo "📱 Testing: $APP"
    echo "-----------------------------------"
    echo ""
    echo "1. Open or focus $APP"
    echo "2. Press Cmd+Alt+Ctrl+Shift+F"
    echo "3. Test ZAPLR (type a search or press Enter)"
    echo "4. Press ESC to close ZAPLR"
    echo ""
    read -p "Press ENTER when done with $APP..."

    # Extract relevant log entries for this app
    echo "" >> "$RESULTS_FILE"
    echo "### Testing: $APP" >> "$RESULTS_FILE"
    echo "" >> "$RESULTS_FILE"

    # Get the last extraction attempt from the log
    echo "Analyzing logs for $APP..."

    # Get target app line
    TARGET_LINE=$(grep "🎯 Target app:" "$LOG_FILE" | tail -1)
    if [ -n "$TARGET_LINE" ]; then
        echo "  ✓ Target app detected: $TARGET_LINE"
        echo "$TARGET_LINE" >> "$RESULTS_FILE"
    else
        echo "  ✗ No target app found in logs"
        echo "  ⚠️ No target app found in logs" >> "$RESULTS_FILE"
    fi

    # Get extraction path
    PATH_LINE=$(grep "📍" "$LOG_FILE" | tail -1)
    if [ -n "$PATH_LINE" ]; then
        echo "  ✓ Extraction path: $PATH_LINE"
        echo "$PATH_LINE" >> "$RESULTS_FILE"
    fi

    # Get raw extraction count
    RAW_LINE=$(grep "🔍 Raw extraction:" "$LOG_FILE" | tail -1)
    if [ -n "$RAW_LINE" ]; then
        echo "  ✓ $RAW_LINE"
        echo "$RAW_LINE" >> "$RESULTS_FILE"
    fi

    # Get deduplication count
    DEDUP_LINE=$(grep "📊 Extracted" "$LOG_FILE" | tail -1)
    if [ -n "$DEDUP_LINE" ]; then
        echo "  ✓ $DEDUP_LINE"
        echo "$DEDUP_LINE" >> "$RESULTS_FILE"
    fi

    # Check for empty results warning
    EMPTY_LINE=$(grep "⚠️ No elements extracted" "$LOG_FILE" | tail -1)
    if [ -n "$EMPTY_LINE" ]; then
        echo "  ⚠️ EMPTY RESULTS DETECTED"
        echo "  ⚠️ EMPTY RESULTS DETECTED" >> "$RESULTS_FILE"
        # Get the possible causes
        grep "   - " "$LOG_FILE" | tail -4 >> "$RESULTS_FILE"
    fi

    # Check for WebArea
    WEBAREA_LINE=$(grep "🌐 Found AXWebArea" "$LOG_FILE" | tail -1)
    if [ -n "$WEBAREA_LINE" ]; then
        echo "  ✓ WebArea detected"
        echo "$WEBAREA_LINE" >> "$RESULTS_FILE"
    fi

    echo "" >> "$RESULTS_FILE"
done

echo ""
echo "✅ Testing complete!"
echo ""
echo "Results saved to: $RESULTS_FILE"
echo "Full logs available at: $LOG_FILE"
echo ""
echo "📊 Summary:"
grep -c "🎯 Target app:" "$LOG_FILE" | xargs echo "  Total tests performed:"
grep -c "⚠️ No elements extracted" "$LOG_FILE" | xargs echo "  Empty results count:"
grep -c "🌐 Found AXWebArea" "$LOG_FILE" | xargs echo "  WebArea apps count:"
echo ""
echo "View results with: cat $RESULTS_FILE"
