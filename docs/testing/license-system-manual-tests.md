# ZAPLR License System - Manual Test Guide

> **Purpose**: This document provides step-by-step manual testing scenarios for the ZAPLR licensing system. Execute these tests to verify trial period tracking, license validation, and offline functionality.

## Prerequisites

- ZAPLR app built and available
- macOS system with Terminal access
- Internet connection (for online tests)
- Optional: Valid Polar.sh license key (for offline mode testing)

---

## Test Scenario 1: Fresh Install (Trial)

**Objective**: Verify that a fresh installation starts a 15-day trial period.

### Steps

1. **Clean existing installation**
   ```bash
   rm -rf ~/Library/Application\ Support/ZAPLR/
   ```

2. **Launch ZAPLR**
   - Open the ZAPLR application

3. **Verify trial status**
   - Open the License menu in the menu bar
   - **Expected**: Status shows "Trial: 15 days remaining"

4. **Test hotkey functionality**
   - Press the configured hotkey (default: Cmd+Shift+Space)
   - **Expected**: Overlay window appears normally

### Pass Criteria

- ✅ Menu displays "Trial: 15 days remaining"
- ✅ Hotkey triggers overlay without showing license popup
- ✅ Directory `~/Library/Application Support/ZAPLR/` is created

---

## Test Scenario 2: Trial Expiry Simulation

**Objective**: Verify that expired trials block app functionality and show appropriate UI.

### Steps

1. **Ensure ZAPLR directory exists**
   ```bash
   mkdir -p ~/Library/Application\ Support/ZAPLR/
   ```

2. **Backdate directory creation to 20+ days ago**
   ```bash
   touch -t 202501010000 ~/Library/Application\ Support/ZAPLR/
   ```

3. **Relaunch ZAPLR**
   - Quit and reopen the application

4. **Verify expired status**
   - Open the License menu
   - **Expected**: Status shows "Trial expired"

5. **Test hotkey blocking**
   - Press the configured hotkey
   - **Expected**: Trial expired popup appears instead of overlay

6. **Verify popup content**
   - **Expected**: Popup shows:
     - "Your 15-day trial has expired" message
     - "Buy License" button
     - "I have a license" button

### Pass Criteria

- ✅ Menu displays "Trial expired"
- ✅ Hotkey blocked and shows trial expired popup
- ✅ Popup contains correct messaging and action buttons

---

## Test Scenario 3: License Activation

**Objective**: Verify license key format validation and API error handling.

### Steps

1. **Open license entry window**
   - From trial expired popup, click "I have a license"
   - OR from License menu, select "Enter License..."

2. **Test invalid format**
   - Enter: `abc123`
   - Click "Activate"
   - **Expected**: Error message "Invalid license key format"

3. **Test valid format but fake key**
   - Enter: `ZAPLR_12345678-1234-1234-1234-123456789012`
   - Click "Activate"
   - **Expected**:
     - Button shows loading indicator
     - After API response: "Invalid or revoked license" error

4. **Test empty input**
   - Clear the text field
   - **Expected**: "Activate" button is disabled

### Pass Criteria

- ✅ Format validation works before API call
- ✅ Loading state shows during validation
- ✅ API error messages display correctly
- ✅ Empty input disables activation button

---

## Test Scenario 4: Buy License Flow

**Objective**: Verify that purchase links open correctly.

### Steps

1. **From trial expired popup**
   - Click "Buy License" button
   - **Expected**: Browser opens to Polar.sh checkout page

2. **Verify URL**
   - Check opened URL contains: `polar.sh/rbaumier/products/zaplr-license`
   - **Expected**: Correct Polar.sh product page

3. **From license entry window**
   - Open License menu → "Enter License..."
   - Click "Buy License" link at bottom
   - **Expected**: Same Polar.sh page opens

4. **From menu bar**
   - Open License menu
   - Click "Buy License"
   - **Expected**: Same Polar.sh page opens

### Pass Criteria

- ✅ All "Buy License" buttons open browser
- ✅ Correct Polar.sh URL with organization and product
- ✅ Links work from all three locations

---

## Test Scenario 5: Offline Mode

**Objective**: Verify graceful offline fallback for previously validated licenses.

> ⚠️ **Note**: This test requires a valid Polar.sh license key. Purchase one from `https://polar.sh/rbaumier/products/zaplr-license` before testing.

### Steps

1. **Activate valid license (while online)**
   - Open License menu → "Enter License..."
   - Enter your valid license key
   - Click "Activate"
   - **Expected**: "License activated successfully!" message
   - **Expected**: Window closes automatically

2. **Verify online licensed status**
   - Open License menu
   - **Expected**: Status shows "Licensed"

3. **Test hotkey with valid license**
   - Press hotkey
   - **Expected**: Overlay appears normally

4. **Disconnect internet**
   - Turn off WiFi
   - OR disconnect ethernet

5. **Relaunch ZAPLR**
   - Quit and reopen the application

6. **Verify offline status**
   - Open License menu
   - **Expected**: Status shows "Licensed (offline, last validated: [date])"

7. **Test hotkey while offline**
   - Press hotkey
   - **Expected**: Overlay still works normally

8. **Reconnect internet**
   - Turn on WiFi/ethernet

9. **Relaunch ZAPLR**
   - Quit and reopen

10. **Verify back online**
    - Open License menu
    - **Expected**: Status shows "Licensed" (without offline indicator)

### Pass Criteria

- ✅ Valid license activates successfully
- ✅ Online status shows "Licensed"
- ✅ Offline status shows "Licensed (offline, last validated: [date])"
- ✅ Hotkey works in both online and offline modes
- ✅ Validation timestamp updates when back online

---

## Test Scenario 6: Menu Actions

**Objective**: Verify all license menu functionality.

### Steps

1. **Open License menu**
   - Click on "License" in the menu bar
   - **Expected**: Menu opens with status and actions

2. **Verify status display**
   - Check top menu item shows current license status
   - **Expected**: Status is non-clickable (disabled)

3. **Test "Enter License..." action**
   - Click "Enter License..."
   - **Expected**: License entry window opens

4. **Close and test "Buy License" action**
   - Close license window
   - Open License menu → Click "Buy License"
   - **Expected**: Browser opens to Polar.sh

5. **Test "Remove License" action** (if licensed)
   - Open License menu
   - **Expected**: "Remove License" option appears only if license exists
   - Click "Remove License"
   - **Expected**:
     - License cleared
     - Status updates to trial status
     - Menu refreshes

### Pass Criteria

- ✅ Menu displays current status correctly
- ✅ "Enter License..." opens entry window
- ✅ "Buy License" opens browser to Polar.sh
- ✅ "Remove License" only appears when licensed
- ✅ "Remove License" clears license and updates status

---

## Test Scenario 7: License Key Format Validation

**Objective**: Verify license key format validation is robust.

### Valid Format Examples

```
ZAPLR_12345678-1234-1234-1234-123456789012
ZAPLR_abcdefgh-abcd-abcd-abcd-abcdefghijkl
ZAPLR_ABCDEFGH-ABCD-ABCD-ABCD-ABCDEFGHIJKL
ZAPLR_a1b2c3d4-5678-90ab-cdef-1234567890ab
```

### Invalid Format Examples

```
ZAPLR_123 (too short)
ZAPLR-12345678-1234-1234-1234-123456789012 (underscore vs hyphen)
12345678-1234-1234-1234-123456789012 (missing prefix)
ZAPLR_12345678_1234_1234_1234_123456789012 (underscores instead of hyphens)
ZAPLR_1234567-1234-1234-1234-123456789012 (wrong segment length)
```

### Steps

1. **Test each valid format**
   - Enter license key
   - **Expected**: No format error, proceeds to API validation

2. **Test each invalid format**
   - Enter license key
   - Click "Activate"
   - **Expected**: "Invalid license key format" error before API call

### Pass Criteria

- ✅ All valid formats pass validation
- ✅ All invalid formats show format error
- ✅ Format validation happens before API call (no loading indicator)

---

## Test Results Template

Use this template to record your test results:

```
Test Date: __________
ZAPLR Version: __________
macOS Version: __________

[ ] Scenario 1: Fresh Install - PASS / FAIL
    Notes: _________________________________

[ ] Scenario 2: Trial Expiry - PASS / FAIL
    Notes: _________________________________

[ ] Scenario 3: License Activation - PASS / FAIL
    Notes: _________________________________

[ ] Scenario 4: Buy License Flow - PASS / FAIL
    Notes: _________________________________

[ ] Scenario 5: Offline Mode - PASS / FAIL
    Notes: _________________________________

[ ] Scenario 6: Menu Actions - PASS / FAIL
    Notes: _________________________________

[ ] Scenario 7: Format Validation - PASS / FAIL
    Notes: _________________________________

Overall Status: PASS / FAIL
Additional Notes:
_______________________________________
_______________________________________
```

---

## Troubleshooting

### Trial period not showing correctly

**Symptom**: Menu shows unexpected trial days remaining

**Solution**:
```bash
# Check directory creation date
ls -lU ~/Library/Application\ Support/ZAPLR/

# Reset trial by deleting directory
rm -rf ~/Library/Application\ Support/ZAPLR/
```

### License validation always fails

**Symptom**: Valid license key shows "Invalid or revoked license"

**Possible causes**:
- Internet connection issue (check offline mode works)
- Polar.sh API is down (permissive fallback should work if previously validated)
- License key revoked in Polar.sh dashboard
- Organization ID mismatch in PolarConfig.swift

**Solution**:
```bash
# Check internet connectivity
ping -c 3 api.polar.sh

# Check stored license key
defaults read com.rbaumier.ZAPLR license_key
```

### Offline mode not working

**Symptom**: App blocks usage when offline despite previous validation

**Solution**:
```bash
# Check validation file exists
ls -l ~/Library/Application\ Support/ZAPLR/.do_not_remove

# Check modification date (should be recent)
ls -lT ~/Library/Application\ Support/ZAPLR/.do_not_remove
```

### Menu not showing license status

**Symptom**: License menu missing or status not displaying

**Solution**:
- Verify ZAPLRApp.swift has license menu integration
- Check `licenseStatus` state variable is bound correctly
- Rebuild app with `./build.sh`

---

## Notes

- **No Automated Tests**: This system relies on manual testing due to filesystem operations and API integration
- **Real License Required**: Scenario 5 (Offline Mode) requires purchasing a license from Polar.sh
- **Permissive Design**: Network errors and edge cases favor allowing usage over blocking
- **Trial Reset**: Deleting `~/Library/Application Support/ZAPLR/` resets the trial (acceptable tradeoff)

---

## Post-Testing Checklist

After completing all scenarios:

- [ ] All scenarios tested and results recorded
- [ ] Any failures documented with reproduction steps
- [ ] Edge cases identified and logged
- [ ] License system ready for production release
