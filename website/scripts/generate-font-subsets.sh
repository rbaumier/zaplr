#!/bin/bash

# Generate Geist Mono font subsets from index.html
# This script extracts all unique characters from index.html and creates optimized font subsets

set -e

echo "🔍 Extracting unique characters from index.html..."

# Extract all unique characters from index.html
CHARS=$(cat index.html | python3 -c "
import sys
text = sys.stdin.read()
unique_chars = ''.join(sorted(set(text)))
# Remove whitespace except space
unique_chars = ''.join(c for c in unique_chars if not c.isspace() or c == ' ')
print(unique_chars)
")

echo "📊 Found $(echo -n "$CHARS" | wc -c) unique characters"

# Create temp directory
TEMP_DIR=$(mktemp -d)
cd "$TEMP_DIR"

echo "📥 Downloading Geist font package..."
npm pack geist --silent > /dev/null 2>&1
tar -xzf geist-*.tgz 2>/dev/null

FONT_DIR="package/dist/fonts/geist-mono"
OUTPUT_DIR="$OLDPWD/public/fonts"

echo "✂️  Creating font subsets..."

# Generate Regular (400) subset
pyftsubset "$FONT_DIR/GeistMono-Regular.ttf" \
  --text="$CHARS" \
  --output-file="$OUTPUT_DIR/geist-mono-400-subset.woff2" \
  --flavor=woff2 \
  --no-hinting

echo "✅ geist-mono-400-subset.woff2 ($(ls -lh "$OUTPUT_DIR/geist-mono-400-subset.woff2" | awk '{print $5}'))"

# Generate SemiBold (600) subset
pyftsubset "$FONT_DIR/GeistMono-SemiBold.ttf" \
  --text="$CHARS" \
  --output-file="$OUTPUT_DIR/geist-mono-600-subset.woff2" \
  --flavor=woff2 \
  --no-hinting

echo "✅ geist-mono-600-subset.woff2 ($(ls -lh "$OUTPUT_DIR/geist-mono-600-subset.woff2" | awk '{print $5}'))"

# Cleanup
cd "$OLDPWD"
rm -rf "$TEMP_DIR"

echo "🎉 Font subsets generated successfully!"
