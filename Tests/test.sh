#!/bin/bash
# ZAPLR Automated Test Runner
# Usage: ./test.sh [scenario_file] [--manual]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCENARIO_FILE="${1:-$SCRIPT_DIR/scenarios/basic_flow.scenario}"
MANUAL_MODE=false

# Check for --manual flag
for arg in "$@"; do
    if [ "$arg" = "--manual" ]; then
        MANUAL_MODE=true
    fi
done

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "======================================"
echo " ZAPLR Automated Test Runner"
echo "======================================"
echo ""

# Check if scenario file exists
if [ ! -f "$SCENARIO_FILE" ]; then
    echo -e "${RED}❌ Scenario file not found: $SCENARIO_FILE${NC}"
    exit 1
fi

echo -e "${BLUE}📋 Scenario:${NC} $SCENARIO_FILE"
echo -e "${BLUE}🤖 Mode:${NC} $([ "$MANUAL_MODE" = true ] && echo "Manual" || echo "Automated")"
echo ""

if [ "$MANUAL_MODE" = true ]; then
    # Manual mode (original behavior)
    echo -e "${YELLOW}📝 Manual Test Mode${NC}"
    echo ""
    echo "Please manually perform these actions:"
    echo ""
    echo "---"
    grep -v "^#" "$SCENARIO_FILE" | grep -v "^name:" | grep -v "^description:" | grep -v "^$" | while read -r line; do
        echo "  $line"
    done
    echo "---"
    echo ""
    echo "Press Enter when you've completed the actions above..."
    read -r

    # Show event log
    if [ -f "/tmp/zaplr-events.jsonl" ]; then
        EVENT_COUNT=$(wc -l < "/tmp/zaplr-events.jsonl" | tr -d ' ')
        echo -e "${GREEN}📝 Found $EVENT_COUNT events in log${NC}"
        echo ""
        echo "Events:"
        jq -r '"\(.event) - \(.timestamp)"' /tmp/zaplr-events.jsonl 2>/dev/null || cat /tmp/zaplr-events.jsonl
    else
        echo -e "${RED}❌ No event log found${NC}"
        exit 1
    fi
else
    # Automated mode using TestRunner.swift
    echo -e "${GREEN}🚀 Running automated test...${NC}"
    echo ""

    # Check if swift is available
    if ! command -v swift &> /dev/null; then
        echo -e "${RED}❌ Swift not found. Install Xcode Command Line Tools.${NC}"
        exit 1
    fi

    # Run TestRunner
    swift "$SCRIPT_DIR/TestRunner.swift" "$SCENARIO_FILE"
    TEST_EXIT_CODE=$?

    if [ $TEST_EXIT_CODE -ne 0 ]; then
        echo ""
        echo -e "${RED}❌ Test execution failed${NC}"
        exit $TEST_EXIT_CODE
    fi
fi

echo ""
echo -e "${GREEN}✅ Test complete${NC}"
echo ""
