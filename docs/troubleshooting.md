# Troubleshooting

## Overlay doesn't appear

**Cause**: Hotkey not registered or already in use

**Solutions:**
1. Check Console.app for "Failed to register hotkey" messages
2. Try quitting other apps that might use Cmd+Shift+Space
3. Restart EKLR from menu bar

## "Accessibility Permission Required" error

**Cause**: macOS accessibility permissions not granted

**Solutions:**
1. Click "Open System Preferences" in error dialog
2. Or manually: System Preferences > Privacy & Security > Accessibility
3. Add EKLR to the list and enable checkbox
4. Restart EKLR

## No elements found

**Possible causes:**
1. App doesn't support accessibility
2. No clickable elements in focused window
3. Extraction timeout on complex window

**Solutions:**
1. Try a different application (Safari, Finder work well)
2. Check that window is actually focused
3. Look for timeout warnings in Console.app

## Slow performance

**Check:**
1. Cold start (first extraction) is slower - this is normal
2. Subsequent searches should be fast (< 16ms)
3. Check Console.app for "⚠️" performance warnings

**Possible causes:**
- Very complex windows (1000+ elements)
- Low-end hardware
- Other apps using high CPU

**Solutions:**
1. Close complex windows
2. Reduce number of browser tabs
3. Check Activity Monitor for CPU usage

## Click doesn't work

**Possible causes:**
1. Element no longer exists (dynamic UI)
2. App doesn't support AXPress action
3. Element is disabled

**Solutions:**
1. Check notification for error message
2. Try searching again (updates element list)
3. Some apps may not support programmatic clicking

## Metal rendering issues

**Symptoms**: No highlights, garbled graphics

**Possible causes:**
1. GPU doesn't support Metal
2. Graphics driver issue

**Solutions:**
1. Check: `sysctl hw.optional.metal` returns 1
2. Update macOS to latest version
3. Report issue with hardware specs

## Hotkey conflicts

**Apps known to conflict:**
- Alfred (uses Cmd+Space by default)
- Spotlight (Cmd+Space)
- Some window managers

**Solution**: Change hotkey in Preferences (coming soon)

## Memory leaks

**Symptom**: Memory usage grows over time

**Check:**
1. Run Instruments with Leaks template
2. Monitor memory in Activity Monitor

**Report**: Include Instruments trace in issue

## Reporting Issues

When reporting issues, please include:
1. macOS version
2. Hardware specs (CPU, RAM)
3. Console.app logs (filter for "EKLR")
4. Steps to reproduce
5. Screenshots if applicable

GitHub Issues: https://github.com/rbaumier/eklr/issues
