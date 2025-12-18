#!/bin/bash
# Generate EdDSA (Ed25519) keys for Sparkle updates
# Run this ONCE and keep the private key safe!

set -e

KEYS_DIR="$(dirname "$0")/../.sparkle-keys"
mkdir -p "$KEYS_DIR"

PRIVATE_KEY="$KEYS_DIR/sparkle_private_key"
PUBLIC_KEY="$KEYS_DIR/sparkle_public_key"

if [ -f "$PRIVATE_KEY" ]; then
    echo "Keys already exist in $KEYS_DIR"
    echo "Public key:"
    cat "$PUBLIC_KEY"
    exit 0
fi

echo "Generating EdDSA keys for Sparkle..."

# Generate Ed25519 private key (raw 32 bytes)
openssl genpkey -algorithm Ed25519 -out "$PRIVATE_KEY.pem"

# Extract raw private key bytes and base64 encode
openssl pkey -in "$PRIVATE_KEY.pem" -outform DER | tail -c 32 | base64 > "$PRIVATE_KEY"

# Extract public key and base64 encode
openssl pkey -in "$PRIVATE_KEY.pem" -pubout -outform DER | tail -c 32 | base64 > "$PUBLIC_KEY"

# Clean up PEM
rm "$PRIVATE_KEY.pem"

echo ""
echo "Keys generated in $KEYS_DIR"
echo ""
echo "PUBLIC KEY (add to Info.plist as SUPublicEDKey):"
cat "$PUBLIC_KEY"
echo ""
echo "IMPORTANT: Keep the private key safe and NEVER commit it to git!"
echo "Add .sparkle-keys/ to .gitignore"

# Add to gitignore if not already there
GITIGNORE="$(dirname "$0")/../.gitignore"
if ! grep -q ".sparkle-keys" "$GITIGNORE" 2>/dev/null; then
    echo ".sparkle-keys/" >> "$GITIGNORE"
    echo "Added .sparkle-keys/ to .gitignore"
fi
