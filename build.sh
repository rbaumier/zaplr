#!/bin/bash
# Dev build (default): builds the app (Xcode builds the Rust library), installs to /Applications and restarts Zaplr.
#   bash build.sh [BUILD_SETTING=value …]
# Release: RELEASE=1 CODE_SIGN_IDENTITY="Developer ID Application: …" bash build.sh
#   additionally re-signs with Developer ID, builds the DMG, notarizes and staples it,
#   and regenerates website/public/appcast.xml with Sparkle's generate_appcast (EdDSA-signed).
set -euo pipefail

APP=build/Build/Products/Release/Zaplr.app
RELEASE=${RELEASE:-0}
PRIVATE_KEY=.sparkle-keys/sparkle_private_key
SPARKLE_BIN=build/SourcePackages/artifacts/sparkle/Sparkle/bin
APPCAST=website/public/appcast.xml

fail() { echo "❌ $*" >&2; exit 1; }

if [ "$RELEASE" = 1 ]; then
    [[ "${CODE_SIGN_IDENTITY:-}" == "Developer ID Application"* ]] \
        || fail "RELEASE=1 needs CODE_SIGN_IDENTITY=\"Developer ID Application: …\""
    [ -f "$PRIVATE_KEY" ] \
        || fail "Sparkle private key missing at $PRIVATE_KEY (export it with $SPARKLE_BIN/generate_keys -x $PRIVATE_KEY)"
fi

echo "🔨 Building Zaplr (Release)..."
# Releases start clean; dev builds stay incremental.
ACTIONS=(build)
[ "$RELEASE" = 1 ] && ACTIONS=(clean build)
# Xcode builds libzaplr.dylib with cargo (Build Rust Library phase), embeds and signs it (Embed Libraries phase) and compiles the icons from Assets.xcassets.
# Arguments are build-setting overrides, e.g. DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- for an ad hoc signature.
xcodebuild -scheme Zaplr -configuration Release -derivedDataPath build "${ACTIONS[@]}" "$@" 2>&1 | tail -10

if [ "$RELEASE" = 1 ]; then
    plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Contents/Info.plist"; }
    VERSION=$(plist CFBundleShortVersionString)
    BUILD_NUMBER=$(plist CFBundleVersion)
    echo "📦 Version $VERSION ($BUILD_NUMBER)"

    DOWNLOAD_DIR=website/public/download
    DMG="$DOWNLOAD_DIR/Zaplr-$VERSION.dmg"
    # hdiutil -ov would overwrite the published DMG of that version.
    [ ! -e "$DMG" ] || fail "$DMG already exists: bump MARKETING_VERSION"

    # Sparkle only offers a higher CFBundleVersion.
    PUBLISHED=$(sed -n 's|.*<sparkle:version>\(.*\)</sparkle:version>.*|\1|p' "$APPCAST" | sort -V | tail -1)
    if [ -n "$PUBLISHED" ]; then
        HIGHEST=$(printf '%s\n%s\n' "$PUBLISHED" "$BUILD_NUMBER" | sort -V | tail -1)
        [ "$BUILD_NUMBER" != "$PUBLISHED" ] && [ "$HIGHEST" = "$BUILD_NUMBER" ] \
            || fail "CURRENT_PROJECT_VERSION ($BUILD_NUMBER) must exceed the published build ($PUBLISHED)"
    fi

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

    echo "💿 Creating DMG..."
    # Built and notarized in build/: the download folder only ever receives a notarized DMG.
    STAGED_DMG="build/Zaplr-$VERSION.dmg"
    STAGING=$(mktemp -d)
    trap 'rm -rf "$STAGING"' EXIT
    mkdir "$STAGING/volume"
    cp -R "$APP" "$STAGING/volume/"
    ln -s /Applications "$STAGING/volume/Applications"
    hdiutil create -volname Zaplr -srcfolder "$STAGING/volume" -ov -format UDZO "$STAGED_DMG"

    echo "📋 Notarizing..."
    xcrun notarytool submit "$STAGED_DMG" --keychain-profile Zaplr --wait
    xcrun stapler staple "$STAGED_DMG"

    echo "📝 Generating appcast.xml..."
    mkdir -p "$DOWNLOAD_DIR"
    mv "$STAGED_DMG" "$DMG"
    # generate_appcast reads every archive in the directory: the latest-version copy steps aside meanwhile.
    LATEST="$DOWNLOAD_DIR/Zaplr.dmg"
    [ ! -e "$LATEST" ] || mv "$LATEST" "$STAGING/Zaplr.dmg"
    if ! "$SPARKLE_BIN/generate_appcast" --ed-key-file "$PRIVATE_KEY" \
        --download-url-prefix https://zaplr.app/download/ -o "$APPCAST" "$DOWNLOAD_DIR"; then
        # Put the download folder back as it was, so a re-run starts over.
        rm -f "$DMG"
        [ ! -e "$STAGING/Zaplr.dmg" ] || mv "$STAGING/Zaplr.dmg" "$LATEST"
        fail "generate_appcast failed: $DOWNLOAD_DIR is restored, $APPCAST may need reverting"
    fi
    cp "$DMG" "$LATEST"
    echo "✅ Release $VERSION ($BUILD_NUMBER): $DMG, appcast updated"
fi

echo "🔄 Quitting Zaplr..."
osascript -e 'tell application "Zaplr" to quit' 2>/dev/null || true
killall Zaplr 2>/dev/null || true
sleep 1

echo "📦 Installing to /Applications..."
rsync -a --delete "$APP/" /Applications/Zaplr.app/
open /Applications/Zaplr.app
echo "✅ Zaplr installed and running"
