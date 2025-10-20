#!/bin/bash

echo "Running 5 focus tests..."

for i in {1..5}; do
  echo ""
  echo "=== TEST $i ==="
  swift test_focus_automation.swift 2>&1 | grep -E "(frontmost now:|isKeyWindow:)"
  sleep 3
done

echo ""
echo "=== SUMMARY ==="
echo "Check if 'frontmost now: com.rbaumier.Zaplr' and 'isKeyWindow: true' appear consistently"
