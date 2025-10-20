#!/bin/bash

echo "=== Spatial Navigation Test ==="
echo ""
echo "Instructions:"
echo "1. Switch to Finder window manually"
echo "2. Press Cmd+Alt+Ctrl+Shift+F to open ZAPLR overlay"
echo "3. Try these arrow keys:"
echo "   - Down arrow (should move to element below)"
echo "   - Right arrow (should move to element to the right)"
echo "   - Up arrow (should move to element above)"
echo "   - Left arrow (should move to element to the left)"
echo "4. Press Escape to close overlay"
echo ""
echo "Monitoring debug log for spatial navigation messages..."
echo ""

# Clear old log entries and start monitoring
tail -f /tmp/zaplr-debug.log | grep --line-buffered -E "(Spatial|🎯|⚠️|moved to index)"
