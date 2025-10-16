# Zaplr Empty Results Investigation - Quick Start Guide

## Quick Commands

### 1. Run Automated Test
```bash
cd /Users/rbaumier/www/eklr
./test_empty_results.sh
```

### 2. Manual Testing
```bash
# Clear log before testing
echo "" > /tmp/zaplr-debug.log

# Use Zaplr (press Cmd+Alt+Ctrl+Shift+F in target app)

# View results
tail -100 /tmp/zaplr-debug.log | grep -E "🎯|📍|🔍|⚠️"
```

### 3. Quick Analysis
```bash
# Show last extraction
tail -50 /tmp/zaplr-debug.log

# Show all target apps tested
grep "🎯 Target app:" /tmp/zaplr-debug.log

# Show which extraction path was used
grep "📍" /tmp/zaplr-debug.log

# Show empty results
grep "⚠️ No elements extracted" /tmp/zaplr-debug.log
```

## What to Look For

### Good Extraction
```
[10:22:00] 🎯 Target app: com.apple.Safari (Safari)
[10:22:00] 📍 Source element is AXWebArea - will use WebArea extraction
[10:22:00] 🔍 Raw extraction: 47 elements from com.apple.Safari
```

### Empty Results
```
[10:22:00] 🎯 Target app: com.apple.finder (Finder)
[10:22:00] 📍 Source element is AXWindow - will use recursive extraction
[10:22:00] 🔍 Raw extraction: 0 elements from com.apple.finder
[10:22:00] ⚠️ No elements extracted - possible causes:
```

## Files

- **Test Script**: `/Users/rbaumier/www/eklr/test_empty_results.sh`
- **Documentation**: `/Users/rbaumier/www/eklr/docs/empty-results-findings.md`
- **Log File**: `/tmp/zaplr-debug.log`
- **Test Results**: `/tmp/zaplr-test-results.txt` (created by test script)

## Implementation Details

See `/Users/rbaumier/www/eklr/TASK6_IMPLEMENTATION_REPORT.md` for complete details.
