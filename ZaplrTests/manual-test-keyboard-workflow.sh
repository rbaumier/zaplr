#!/bin/bash

# Manual Test Script for Keyboard Workflow
# This script guides you through manual testing of the keyboard workflow

set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}  Zaplr Keyboard Workflow Manual Test${NC}"
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo ""

# Step 1: Check if Zaplr is running
echo -e "${YELLOW}Step 1: Checking if Zaplr is running...${NC}"
if pgrep -x "Zaplr" > /dev/null; then
    echo -e "${GREEN}✅ Zaplr is running${NC}"
else
    echo -e "${RED}❌ Zaplr is NOT running${NC}"
    echo -e "   Please launch Zaplr and run this script again"
    exit 1
fi
echo ""

# Step 2: Check if another app is focused
echo -e "${YELLOW}Step 2: Checking focused application...${NC}"
FOCUSED_APP=$(osascript -e 'tell application "System Events" to get name of first application process whose frontmost is true')
echo -e "   Current focused app: ${BLUE}${FOCUSED_APP}${NC}"

if [ "$FOCUSED_APP" = "Zaplr" ]; then
    echo -e "${RED}⚠️  Zaplr is currently focused${NC}"
    echo -e "   Please focus another application (Safari, TextEdit, etc.)"
    echo -e "   Then run this script again"
    exit 1
else
    echo -e "${GREEN}✅ Another app is focused (good for testing)${NC}"
fi
echo ""

# Step 3: Instructions for manual testing
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}  Manual Test Instructions${NC}"
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo ""

echo -e "${YELLOW}You will now perform the following steps:${NC}"
echo ""
echo -e "1️⃣  Press ${GREEN}CMD+Shift+Option+Control+F${NC} (Zaplr trigger hotkey)"
echo -e "   ${BLUE}→ Expected: Overlay window should appear${NC}"
echo ""
echo -e "2️⃣  Press ${GREEN}CMD+,${NC} (comma)"
echo -e "   ${BLUE}→ Expected: Preferences window should open${NC}"
echo -e "   ${BLUE}→ Expected: Overlay should automatically hide${NC}"
echo ""
echo -e "3️⃣  Press ${GREEN}CMD+W${NC}"
echo -e "   ${BLUE}→ Expected: Preferences window should close${NC}"
echo -e "   ${BLUE}→ Expected: Should NOT close the background app (${FOCUSED_APP})${NC}"
echo ""
echo -e "4️⃣  Check focus:"
echo -e "   ${BLUE}→ Expected: Focus should return to ${FOCUSED_APP}${NC}"
echo ""

read -p "Press ENTER when ready to start the test..."

echo ""
echo -e "${GREEN}Starting test in 3 seconds...${NC}"
sleep 1
echo -e "${GREEN}2...${NC}"
sleep 1
echo -e "${GREEN}1...${NC}"
sleep 1
echo -e "${GREEN}GO!${NC}"
echo ""

# Monitor logs during test
echo -e "${YELLOW}Monitoring Zaplr logs...${NC}"
echo -e "${BLUE}(Press Ctrl+C when test is complete)${NC}"
echo ""

# Tail the debug log and filter for relevant events
tail -f /tmp/zaplr-debug.log 2>/dev/null | grep --line-buffered -E "(🔔|🎹|⚙️|🪟|HOTKEY|KeyboardEventManager|Preferences)" &
LOG_PID=$!

echo ""
echo -e "${YELLOW}Now perform the test steps...${NC}"
echo ""

# Wait for user to complete test
read -p "Press ENTER when you've completed all test steps..."

# Kill log monitoring
kill $LOG_PID 2>/dev/null

echo ""
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}  Test Verification${NC}"
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo ""

# Check final state
FINAL_FOCUSED_APP=$(osascript -e 'tell application "System Events" to get name of first application process whose frontmost is true')
echo -e "Final focused app: ${BLUE}${FINAL_FOCUSED_APP}${NC}"

if [ "$FINAL_FOCUSED_APP" = "$FOCUSED_APP" ]; then
    echo -e "${GREEN}✅ Focus correctly returned to original app${NC}"
else
    echo -e "${RED}❌ Focus did NOT return to original app${NC}"
    echo -e "   Expected: ${FOCUSED_APP}"
    echo -e "   Got: ${FINAL_FOCUSED_APP}"
fi

echo ""
echo -e "${YELLOW}Did the test pass all checkpoints?${NC}"
echo -e "1. Overlay appeared on trigger hotkey? (y/n)"
read -r overlay_ok

echo -e "2. Preferences opened on CMD+comma? (y/n)"
read -r prefs_opened

echo -e "3. Overlay automatically hid when preferences opened? (y/n)"
read -r overlay_hid

echo -e "4. CMD+W closed preferences (not background app)? (y/n)"
read -r cmd_w_ok

echo -e "5. Focus returned to original app? (y/n)"
read -r focus_ok

echo ""
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}  Test Results${NC}"
echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}"
echo ""

ALL_OK=true

if [ "$overlay_ok" = "y" ]; then
    echo -e "✅ Overlay appeared: ${GREEN}PASS${NC}"
else
    echo -e "❌ Overlay appeared: ${RED}FAIL${NC}"
    ALL_OK=false
fi

if [ "$prefs_opened" = "y" ]; then
    echo -e "✅ Preferences opened: ${GREEN}PASS${NC}"
else
    echo -e "❌ Preferences opened: ${RED}FAIL${NC}"
    ALL_OK=false
fi

if [ "$overlay_hid" = "y" ]; then
    echo -e "✅ Overlay auto-hid: ${GREEN}PASS${NC}"
else
    echo -e "❌ Overlay auto-hid: ${RED}FAIL${NC}"
    ALL_OK=false
fi

if [ "$cmd_w_ok" = "y" ]; then
    echo -e "✅ CMD+W worked correctly: ${GREEN}PASS${NC}"
else
    echo -e "❌ CMD+W worked correctly: ${RED}FAIL${NC}"
    ALL_OK=false
fi

if [ "$focus_ok" = "y" ] && [ "$FINAL_FOCUSED_APP" = "$FOCUSED_APP" ]; then
    echo -e "✅ Focus restored: ${GREEN}PASS${NC}"
else
    echo -e "❌ Focus restored: ${RED}FAIL${NC}"
    ALL_OK=false
fi

echo ""
if [ "$ALL_OK" = true ]; then
    echo -e "${GREEN}═══════════════════════════════════════${NC}"
    echo -e "${GREEN}  🎉 ALL TESTS PASSED! 🎉${NC}"
    echo -e "${GREEN}═══════════════════════════════════════${NC}"
    exit 0
else
    echo -e "${RED}═══════════════════════════════════════${NC}"
    echo -e "${RED}  ❌ SOME TESTS FAILED ❌${NC}"
    echo -e "${RED}═══════════════════════════════════════${NC}"
    echo ""
    echo -e "${YELLOW}Check the logs at /tmp/zaplr-debug.log for details${NC}"
    exit 1
fi
