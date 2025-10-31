#!/bin/bash
# Run all automated tests for Zaplr
# This script launches Zaplr once in test mode, then runs all test scenarios

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_PATH="/Applications/Zaplr.app"
WAL_PATH="/tmp/zaplr-events.jsonl"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo "======================================"
echo " Zaplr Full Test Suite"
echo "======================================"
echo ""

# Kill existing Zaplr
echo "Stopping existing Zaplr instances..."
killall -9 Zaplr 2>/dev/null || true
sleep 1

# Start Zaplr in test mode (in background)
echo "Launching Zaplr in test mode..."
rm -f "$WAL_PATH"
export Zaplr_TEST_MODE=1
open -a "$APP_PATH" --env Zaplr_TEST_MODE=1
sleep 3

echo -e "${GREEN}✅ Zaplr running in test mode${NC}"
echo ""

# Check if app is running
if ! pgrep -x "Zaplr" > /dev/null; then
    echo -e "${RED}❌ Zaplr failed to start${NC}"
    exit 1
fi

# Run each test scenario
PASSED=0
FAILED=0

for scenario in "$SCRIPT_DIR"/scenarios/*.scenario; do
    scenario_name=$(basename "$scenario")
    echo ""
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}Testing: $scenario_name${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    # Clear event log before each test
    rm -f "$WAL_PATH"

    # Execute the scenario (just the actions, Zaplr is already running)
    if swift "$SCRIPT_DIR/execute_scenario.swift" "$scenario"; then
        echo -e "${GREEN}✅ PASSED${NC}"
        ((PASSED++))
    else
        echo -e "${RED}❌ FAILED${NC}"
        ((FAILED++))
    fi

    sleep 2
done

# Stop Zaplr
echo ""
echo "Stopping Zaplr..."
killall Zaplr 2>/dev/null || true

# Summary
echo ""
echo "======================================"
echo " Test Summary"
echo "======================================"
echo -e "Passed: ${GREEN}$PASSED${NC}"
echo -e "Failed: ${RED}$FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✅ All tests passed!${NC}"
    exit 0
else
    echo -e "${RED}❌ Some tests failed${NC}"
    exit 1
fi
