# Zaplr

macOS menu bar app to reach any on-screen element from the keyboard. Press ⌥Z, type part of a button, link or field label, and press Return to click it.

## Usage

| Shortcut | Action |
|---|---|
| ⌥Z | Show the search panel over the focused window (press again to rescan, or to leave input-only mode) |
| ⌥I | Show only text inputs |
| type | Fuzzy-search titles, aria-labels, placeholders and values; `a b` searches `b` near the best match for `a` |
| ↑ ↓ ← → | Move the selection spatially |
| Return / ⌘Return / ⌥Return | Click (a text field gets focus instead) / ⌘-click / right-click the selection |
| ⌘1 … ⌘5 | Click a numbered element |
| Esc | Close; if you moved the selection or typed a query, also focus the selected element |
| ⌘, | Settings |

Needs macOS 14+ on Apple silicon (arm64 only), and the Accessibility permission (System Settings > Privacy & Security > Accessibility; on first launch Zaplr asks for it and appears in that list).

## Build

Prerequisites: Xcode with the macOS 14 SDK or later, and a Rust toolchain (`cargo`, via [rustup](https://rustup.rs)).

```bash
bash build.sh                                                # builds, quits Zaplr, installs it in /Applications and restarts it
xcodebuild test -scheme Zaplr -destination 'platform=macOS'  # Swift tests
cd Zaplr/Rust && cargo test                                  # Rust tests
```

Xcode builds the Rust library itself (`cargo build --release --target aarch64-apple-darwin` in the "Build Rust Library" phase). It looks for `cargo` in `$CARGO_HOME/bin` (default `~/.cargo/bin`), `/opt/homebrew/bin` and `/usr/local/bin` before `PATH`, so rustup and Homebrew installs both work.

The project signs with the maintainer's development team. Outside that team, sign ad hoc by appending `DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=-` to `bash build.sh` or `xcodebuild` (or pass your own `DEVELOPMENT_TEAM=<team id>`). An ad hoc signature changes on every build, so macOS asks for the Accessibility permission again after each rebuild.

## Release

1. Bump `CURRENT_PROJECT_VERSION` (integer, compared by Sparkle; `build.sh` refuses a build number that doesn't exceed the one in `website/public/appcast.xml`) and `MARKETING_VERSION` (`build.sh` refuses a version whose `Zaplr-<version>.dmg` already exists) in the Xcode project.
2. Once, export the Sparkle EdDSA private key: `build/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x .sparkle-keys/sparkle_private_key` (the tools appear after a first `bash build.sh`; without `-x`, `generate_keys` creates the key in the Keychain and prints the `SUPublicEDKey`).
3. `RELEASE=1 CODE_SIGN_IDENTITY="Developer ID Application: …" bash build.sh` re-signs with Developer ID, builds `build/Zaplr-<version>.dmg`, notarizes and staples it (notarytool keychain profile `Zaplr`), moves it to `website/public/download/`, regenerates `website/public/appcast.xml` with Sparkle's `generate_appcast` and then copies the DMG to `Zaplr.dmg`. A failed step leaves the download folder as it was, so the same version can be re-run.
4. Deploy the website.

Architecture notes live in `CLAUDE.md`.

## License

MIT, see [LICENSE](LICENSE).
