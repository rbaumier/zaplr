#!/bin/bash
# Sign a DMG for Sparkle updates using EdDSA
# Usage: ./scripts/sign_update.sh [path-to-dmg]

set -e

SCRIPT_DIR="$(dirname "$0")"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
PRIVATE_KEY_PATH="$PROJECT_DIR/.sparkle-keys/sparkle_private_key"

# Find the DMG to sign
if [ -n "$1" ]; then
    DMG_PATH="$1"
else
    # Default to latest versioned DMG
    DMG_PATH=$(ls -t "$PROJECT_DIR/website/public/download"/Zaplr-*.dmg 2>/dev/null | head -1)
fi

if [ ! -f "$DMG_PATH" ]; then
    echo "Error: DMG not found: $DMG_PATH"
    exit 1
fi

if [ ! -f "$PRIVATE_KEY_PATH" ]; then
    echo "Error: Private key not found at $PRIVATE_KEY_PATH"
    echo "Run 'scripts/generate_sparkle_keys.sh' first"
    exit 1
fi

echo "Signing: $DMG_PATH"

# Try to use Sparkle's sign_update tool if available
SPARKLE_SIGN_TOOL="$HOME/Library/Developer/Xcode/DerivedData/Zaplr-*/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update"
SPARKLE_SIGN_TOOL=$(ls $SPARKLE_SIGN_TOOL 2>/dev/null | head -1 || echo "")

if [ -n "$SPARKLE_SIGN_TOOL" ] && [ -f "$SPARKLE_SIGN_TOOL" ]; then
    echo "Using Sparkle sign_update tool..."
    SIGN_OUTPUT=$("$SPARKLE_SIGN_TOOL" "$DMG_PATH" --ed-key-file "$PRIVATE_KEY_PATH")
    SIGNATURE=$(echo "$SIGN_OUTPUT" | grep -o 'edSignature="[^"]*"' | cut -d'"' -f2)
    SIGN_LENGTH=$(echo "$SIGN_OUTPUT" | grep -o 'length="[^"]*"' | cut -d'"' -f2)
else
    echo "Sparkle sign_update tool not found."
    echo "Build the project in Xcode first to download Sparkle package."
    echo ""
    echo "Alternative: Using manual EdDSA signing..."

    # Manual EdDSA signing using openssl
    # This requires the private key in PEM format, which we don't have
    # For now, output instructions
    echo ""
    echo "To sign manually after building in Xcode:"
    echo "1. Open Xcode and build the project"
    echo "2. Find sign_update in DerivedData/Zaplr-*/SourcePackages/artifacts/sparkle/Sparkle/bin/"
    echo "3. Run: sign_update \"$DMG_PATH\" --ed-key-file \"$PRIVATE_KEY_PATH\""
    exit 1
fi

echo ""
echo "EdDSA Signature: $SIGNATURE"
echo ""

# Update appcast.xml with the signature
APPCAST_PATH="$PROJECT_DIR/website/public/appcast.xml"
if [ -f "$APPCAST_PATH" ]; then
    # Replace NEEDS_SIGNING with actual signature
    sed -i '' "s/sparkle:edSignature=\"NEEDS_SIGNING\"/sparkle:edSignature=\"$SIGNATURE\"/" "$APPCAST_PATH"
    # Update length if extracted from sign_update output
    if [ -n "$SIGN_LENGTH" ]; then
        sed -i '' "s/length=\"[^\"]*\"/length=\"$SIGN_LENGTH\"/" "$APPCAST_PATH"
    fi
    echo "Updated appcast.xml with signature"
else
    echo "Warning: appcast.xml not found at $APPCAST_PATH"
fi
