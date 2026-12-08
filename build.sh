#!/bin/bash
# Dev build (default): builds Rust + app, installs to /Applications and restarts Zaplr.
# Release: RELEASE=1 CODE_SIGN_IDENTITY="Developer ID Application: …" bash build.sh
#   additionally re-signs with Developer ID, builds the DMG, notarizes and staples it,
#   signs it with Sparkle's EdDSA key and rewrites website/public/appcast.xml.
set -euo pipefail

APP=build/Build/Products/Release/Zaplr.app
RELEASE=${RELEASE:-0}
PRIVATE_KEY=.sparkle-keys/sparkle_private_key

fail() { echo "❌ $*" >&2; exit 1; }

if [ "$RELEASE" = 1 ]; then
    [[ "${CODE_SIGN_IDENTITY:-}" == "Developer ID Application"* ]] \
        || fail "RELEASE=1 needs CODE_SIGN_IDENTITY=\"Developer ID Application: …\""
    [ -f "$PRIVATE_KEY" ] || fail "Sparkle private key missing at $PRIVATE_KEY (scripts/generate_sparkle_keys.sh)"
fi

echo "🦀 Building Rust library..."
(cd Zaplr/Rust && cargo build --release)
mkdir -p Zaplr/Frameworks
cp Zaplr/Rust/target/release/libzaplr.dylib Zaplr/Frameworks/

echo "🔨 Building Zaplr (Release)..."
# Xcode embeds and signs libzaplr.dylib (Embed Libraries phase) and compiles the icons from Assets.xcassets.
xcodebuild -scheme Zaplr -configuration Release -derivedDataPath build clean build 2>&1 | tail -10

if [ "$RELEASE" = 1 ]; then
    echo "🔏 Signing with $CODE_SIGN_IDENTITY..."
    # Inside-out, no --deep: https://sparkle-project.org/documentation/sandboxing/#code-signing
    sign() { codesign --force --timestamp --options runtime --sign "$CODE_SIGN_IDENTITY" "$@"; }
    SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
    sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
    sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
    sign "$SPARKLE/Versions/B/Autoupdate"
    sign "$SPARKLE/Versions/B/Updater.app"
    sign "$SPARKLE"
    sign "$APP/Contents/Frameworks/libzaplr.dylib"
    sign "$APP"
    codesign --verify --deep --strict "$APP"

    plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Contents/Info.plist"; }
    VERSION=$(plist CFBundleShortVersionString)
    BUILD_NUMBER=$(plist CFBundleVersion)
    MIN_OS=$(plist LSMinimumSystemVersion)
    echo "📦 Version $VERSION ($BUILD_NUMBER), macOS $MIN_OS+"

    echo "💿 Creating DMG..."
    DOWNLOAD_DIR=website/public/download
    DMG="$DOWNLOAD_DIR/Zaplr-$VERSION.dmg"
    mkdir -p "$DOWNLOAD_DIR"
    STAGING=$(mktemp -d)
    trap 'rm -rf "$STAGING"' EXIT
    cp -R "$APP" "$STAGING/"
    ln -s /Applications "$STAGING/Applications"
    hdiutil create -volname Zaplr -srcfolder "$STAGING" -ov -format UDZO "$DMG"

    echo "📋 Notarizing..."
    xcrun notarytool submit "$DMG" --keychain-profile Zaplr --wait
    xcrun stapler staple "$DMG"
    cp "$DMG" "$DOWNLOAD_DIR/Zaplr.dmg"

    echo "🔐 Signing DMG with EdDSA..."
    SIGN_UPDATE=build/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update
    [ -x "$SIGN_UPDATE" ] || fail "Sparkle sign_update not found at $SIGN_UPDATE"
    # Prints: sparkle:edSignature="…" length="…"
    ENCLOSURE_SIGNATURE=$("$SIGN_UPDATE" --ed-key-file "$PRIVATE_KEY" "$DMG")

    echo "📝 Updating appcast.xml..."
    cat > website/public/appcast.xml << EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
    <channel>
        <title>Zaplr Updates</title>
        <link>https://zaplr.app/appcast.xml</link>
        <description>Most recent updates to Zaplr</description>
        <language>en</language>
        <item>
            <title>Version $VERSION</title>
            <pubDate>$(date -R)</pubDate>
            <sparkle:version>$BUILD_NUMBER</sparkle:version>
            <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>$MIN_OS</sparkle:minimumSystemVersion>
            <enclosure url="https://zaplr.app/download/Zaplr-$VERSION.dmg"
                       $ENCLOSURE_SIGNATURE
                       type="application/octet-stream"/>
        </item>
    </channel>
</rss>
EOF
    echo "✅ Release $VERSION ($BUILD_NUMBER): $DMG, appcast updated"
fi

echo "📦 Installing to /Applications..."
rsync -a --delete "$APP/" /Applications/Zaplr.app/

echo "🔄 Restarting Zaplr..."
osascript -e 'tell application "Zaplr" to quit' 2>/dev/null || true
killall Zaplr 2>/dev/null || true
sleep 1
open /Applications/Zaplr.app
echo "✅ Zaplr installed and running"
