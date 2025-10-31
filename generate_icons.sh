#!/bin/bash

# Script to generate app icons from the logo SVG

set -e

LOGO_SVG="website/logo/logo.svg"
OUTPUT_DIR="Zaplr/Assets.xcassets/AppIcon.appiconset"
TEMP_DIR="/tmp/zaplr_icons"

# Create temp directory
mkdir -p "$TEMP_DIR"

# Create a colored version of the logo with dark blue background
cat > "$TEMP_DIR/icon-colored.svg" <<'EOF'
<svg viewBox="0 0 100 100" xmlns="http://www.w3.org/2000/svg">
  <!-- Background with rounded corners -->
  <rect width="100" height="100" rx="22" fill="#0a1120"/>

  <!-- Logo centered and scaled -->
  <g transform="translate(28, 20) scale(3.1)">
    <!-- Forme du haut -->
    <path d="M 0 0 L 14 0 L 14 9.333 L 9.333 9.333 L 9.333 4.667 L 0 4.667 Z" fill="white"/>
    <rect x="0" y="4.667" width="9.333" height="1" fill="rgba(255,255,255,0.5)"/>
    <rect x="9.333" y="9.333" width="4.667" height="1" fill="rgba(255,255,255,0.5)"/>
    <!-- Forme du bas -->
    <path d="M 0 9.333 L 4.667 9.333 L 4.667 14 L 14 14 L 14 18.667 L 0 18.667 Z" fill="white"/>
    <rect x="0" y="18.667" width="14" height="1" fill="rgba(255,255,255,0.5)"/>
  </g>
</svg>
EOF

echo "🎨 Generating app icons..."

# macOS icon sizes
sizes=(16 32 64 128 256 512 1024)

for size in "${sizes[@]}"; do
    echo "  Generating ${size}x${size}..."
    rsvg-convert -w $size -h $size "$TEMP_DIR/icon-colored.svg" > "$TEMP_DIR/${size}.png"
done

# Copy to the right locations in Assets.xcassets
echo "📦 Copying icons to Assets.xcassets..."

# macOS specific sizes
cp "$TEMP_DIR/16.png" "$OUTPUT_DIR/16-mac.png"
cp "$TEMP_DIR/32.png" "$OUTPUT_DIR/32-mac.png"
cp "$TEMP_DIR/64.png" "$OUTPUT_DIR/64-mac.png"
cp "$TEMP_DIR/128.png" "$OUTPUT_DIR/128-mac.png"
cp "$TEMP_DIR/256.png" "$OUTPUT_DIR/256-mac.png"
cp "$TEMP_DIR/512.png" "$OUTPUT_DIR/512-mac.png"
cp "$TEMP_DIR/1024.png" "$OUTPUT_DIR/1024-mac.png"

# Also generate .icns file for backward compatibility
echo "📦 Generating .icns file..."
mkdir -p "$TEMP_DIR/AppIcon.iconset"

cp "$TEMP_DIR/16.png" "$TEMP_DIR/AppIcon.iconset/icon_16x16.png"
cp "$TEMP_DIR/32.png" "$TEMP_DIR/AppIcon.iconset/icon_16x16@2x.png"
cp "$TEMP_DIR/32.png" "$TEMP_DIR/AppIcon.iconset/icon_32x32.png"
cp "$TEMP_DIR/64.png" "$TEMP_DIR/AppIcon.iconset/icon_32x32@2x.png"
cp "$TEMP_DIR/128.png" "$TEMP_DIR/AppIcon.iconset/icon_128x128.png"
cp "$TEMP_DIR/256.png" "$TEMP_DIR/AppIcon.iconset/icon_128x128@2x.png"
cp "$TEMP_DIR/256.png" "$TEMP_DIR/AppIcon.iconset/icon_256x256.png"
cp "$TEMP_DIR/512.png" "$TEMP_DIR/AppIcon.iconset/icon_256x256@2x.png"
cp "$TEMP_DIR/512.png" "$TEMP_DIR/AppIcon.iconset/icon_512x512.png"
cp "$TEMP_DIR/1024.png" "$TEMP_DIR/AppIcon.iconset/icon_512x512@2x.png"

iconutil -c icns "$TEMP_DIR/AppIcon.iconset" -o "Zaplr/AppIcon.icns"

# Also update the iconset in Assets
cp "$TEMP_DIR/16.png" "$OUTPUT_DIR/icon_16x16.png"
cp "$TEMP_DIR/32.png" "$OUTPUT_DIR/icon_16x16@2x.png"
cp "$TEMP_DIR/32.png" "$OUTPUT_DIR/icon_32x32.png"
cp "$TEMP_DIR/64.png" "$OUTPUT_DIR/icon_32x32@2x.png"
cp "$TEMP_DIR/128.png" "$OUTPUT_DIR/icon_128x128.png"
cp "$TEMP_DIR/256.png" "$OUTPUT_DIR/icon_128x128@2x.png"
cp "$TEMP_DIR/256.png" "$OUTPUT_DIR/icon_256x256.png"
cp "$TEMP_DIR/512.png" "$OUTPUT_DIR/icon_256x256@2x.png"
cp "$TEMP_DIR/512.png" "$OUTPUT_DIR/icon_512x512.png"
cp "$TEMP_DIR/1024.png" "$OUTPUT_DIR/icon_512x512@2x.png"

# Clean up
rm -rf "$TEMP_DIR"

echo "✅ Icons generated successfully!"
echo "   - App icon: Zaplr/AppIcon.icns"
echo "   - Asset catalog: $OUTPUT_DIR"
