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

Needs the Accessibility permission (System Settings > Privacy & Security > Accessibility).

## Build

```bash
bash build.sh                       # Rust → Xcode → DMG → appcast → install in /Applications
NOTARIZE=1 bash build.sh            # same, notarized
cd Zaplr/Rust && cargo test         # Rust tests
xcodebuild test -scheme Zaplr -destination 'platform=macOS'   # Swift tests (build the Rust dylib first)
```

Architecture notes live in `CLAUDE.md`; licensing in `docs/LICENSE_SYSTEM.md`.
