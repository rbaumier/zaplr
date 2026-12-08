# Zaplr

macOS menu bar app to reach any on-screen element from the keyboard. Press ⌥Z, type part of a button, link or field label, and press Return to click it.

## Usage

| Shortcut | Action |
|---|---|
| ⌥Z | Show the search panel over the focused window (press again to rescan) |
| ⌥I | Show only text inputs |
| type | Fuzzy-search titles, aria-labels, placeholders and values; a space searches around the selected element |
| ↑ ↓ ← → | Move the selection spatially |
| Return / ⌘Return / ⌥Return | Click / ⌘-click / right-click the selection |
| ⌘1 … ⌘5 | Click a numbered element |
| Esc | Close and focus the selected element |
| ⌃⌥⇧⌘R | Rescan |
| ⌘, | Settings |

Needs macOS 14+ on Apple silicon (arm64 only), and the Accessibility permission (System Settings > Privacy & Security > Accessibility).

## Build

```bash
bash build.sh                       # Rust → Xcode → install in /Applications and restart
cd Zaplr/Rust && cargo test         # Rust tests
xcodebuild test -scheme Zaplr -destination 'platform=macOS'   # Swift tests (build the Rust dylib first)
```

## Release

1. Bump `CURRENT_PROJECT_VERSION` (integer, compared by Sparkle; must exceed the installed build) and, if needed, `MARKETING_VERSION` in the Xcode project.
2. `RELEASE=1 CODE_SIGN_IDENTITY="Developer ID Application: …" bash build.sh` re-signs with Developer ID, builds `website/public/download/Zaplr-<version>.dmg`, notarizes and staples it (notarytool keychain profile `Zaplr`), copies it to `Zaplr.dmg`, EdDSA-signs it with `.sparkle-keys/sparkle_private_key` and rewrites `website/public/appcast.xml`.
3. Deploy the website.

Architecture notes live in `CLAUDE.md`; licensing in `docs/LICENSE_SYSTEM.md`.
