<div align="center">

<img src=".github/assets/logo.png" width="128" alt="Zaplr logo">

# Zaplr

**Click anything on your Mac without touching the mouse.**

Press <kbd>⌥</kbd><kbd>Z</kbd>, type a few letters of a button, link or field, hit <kbd>Return</kbd>.

[![Download](https://img.shields.io/badge/Download-Zaplr.dmg-4f46e5?style=for-the-badge&logo=apple&logoColor=white)](https://zaplr.app/download/Zaplr.dmg)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)
![Apple silicon](https://img.shields.io/badge/Apple%20silicon-arm64-black)
![Swift](https://img.shields.io/badge/Swift-F05138?logo=swift&logoColor=white)
![Rust](https://img.shields.io/badge/Rust-000000?logo=rust&logoColor=white)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

[Website](https://zaplr.app) · [Download](https://zaplr.app/download/Zaplr.dmg) · [Report a bug](https://github.com/rbaumier/zaplr/issues)

<img src=".github/assets/fuzzy.gif" width="800" alt="Typing a few letters to pick a button on a GitHub page">

</div>

## Why

I wanted to drive my whole Mac from the keyboard. Vimium is great, but it stops at the browser. Homerow, Shortcat and Wooshy go further, yet none of them was all three things at once:

- **Simple.** One workflow, no modes to learn: hotkey, type what you see, Return.
- **Everywhere.** Native apps, browsers, Electron, Catalyst. If macOS Accessibility can see it, Zaplr can click it.
- **Instant.** Boxes have to be on screen before you finish reaching for the next key.

I couldn't find it, so I built Zaplr.

## Features

- **Fuzzy search on what you see.** Titles, labels, aria-labels, placeholders and values all match, typos included. `draft s` finds the "Save" closest to "Draft".
- **Spatial navigation.** Arrow keys move to the nearest box in that direction, like a TV remote.
- **Every app.** Native AppKit and SwiftUI, Catalyst, WebKit, Chromium and Electron, all through the macOS Accessibility API.
- **Fast.** Boxes appear in milliseconds: the tree walk batches its reads and the search and label placement run in Rust.
- **Inputs only.** <kbd>⌥</kbd><kbd>I</kbd> shows just the text fields, to jump to a search box or a chat input.
- **Private.** No account, no telemetry. The only network call is the update check (Sparkle, EdDSA-signed). Password fields are never read.

<div align="center">
<img src=".github/assets/spatial.gif" width="800" alt="Moving between boxes with the arrow keys">
</div>

## Install

1. [Download Zaplr.dmg](https://zaplr.app/download/Zaplr.dmg) and drag Zaplr to Applications.
2. Launch it and grant the Accessibility permission when asked (System Settings › Privacy & Security › Accessibility).
3. Press <kbd>⌥</kbd><kbd>Z</kbd> in any app.

Requires macOS 14 or later on Apple silicon. Sparkle keeps it up to date.

## Shortcuts

| Keys | Action |
|---|---|
| <kbd>⌥</kbd><kbd>Z</kbd> | Show the boxes over the focused window (again: rescan) |
| <kbd>⌥</kbd><kbd>I</kbd> | Show only text inputs |
| *type* | Fuzzy search; `a b` searches `b` near the best match for `a` |
| <kbd>↑</kbd> <kbd>↓</kbd> <kbd>←</kbd> <kbd>→</kbd> | Move the selection spatially |
| <kbd>Return</kbd> | Click (a text field gets focus instead) |
| <kbd>⌘</kbd><kbd>Return</kbd> / <kbd>⌥</kbd><kbd>Return</kbd> | ⌘-click / right-click |
| <kbd>⌘</kbd><kbd>1</kbd> … <kbd>⌘</kbd><kbd>5</kbd> | Click a numbered result |
| <kbd>Esc</kbd> | Close; if you moved the selection or typed, focus the selected element |
| <kbd>⌘</kbd><kbd>,</kbd> | Settings (rebind the hotkeys) |

The default hotkeys follow your keyboard layout: on AZERTY, Dvorak or a Cyrillic layout they sit on the key that types Z and I.

## How it works

```
⌥Z → Carbon hotkey
   → Accessibility tree walk of the focused window (Swift, off the main thread, batched AX reads)
   → fuzzy index + label placement + spatial navigation (Rust, via swift-bridge)
   → boxes drawn with Core Animation in a transparent panel
   → AXPress / AX focus / synthetic click on Return
```

Architecture notes and design decisions live in [`CLAUDE.md`](CLAUDE.md).

## Build from source

Prerequisites: Xcode with the macOS 14 SDK or later, and a Rust toolchain ([rustup](https://rustup.rs)).

```bash
git clone https://github.com/rbaumier/zaplr.git && cd zaplr
bash build.sh DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=-   # ad hoc signed build, installed in /Applications
```

Xcode builds the Rust library itself (`cargo build --release --target aarch64-apple-darwin`); it finds `cargo` in `$CARGO_HOME/bin` (default `~/.cargo/bin`), `/opt/homebrew/bin` and `/usr/local/bin` before `PATH`. An ad hoc signature changes on every build, so macOS asks for the Accessibility permission again after each rebuild; pass your own `DEVELOPMENT_TEAM=<team id>` to avoid it.

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS'   # Swift tests
cd Zaplr/Rust && cargo test                                    # Rust tests
```

## Contributing

Bug reports and pull requests are welcome. If an app or a page gives wrong boxes, open an issue with the app (and URL for web pages): extraction quirks are app-specific and that detail is what makes them fixable.

<details>
<summary>Releasing (maintainers)</summary>

1. Bump `CURRENT_PROJECT_VERSION` (integer, compared by Sparkle; `build.sh` refuses a build number that doesn't exceed the one in `website/public/appcast.xml`) and `MARKETING_VERSION` (`build.sh` refuses a version whose `Zaplr-<version>.dmg` already exists) in the Xcode project.
2. Once, export the Sparkle EdDSA private key: `build/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x .sparkle-keys/sparkle_private_key` (the tools appear after a first `bash build.sh`; without `-x`, `generate_keys` creates the key in the Keychain and prints the `SUPublicEDKey`).
3. `RELEASE=1 CODE_SIGN_IDENTITY="Developer ID Application: …" bash build.sh` re-signs with Developer ID, builds `build/Zaplr-<version>.dmg`, notarizes and staples it (notarytool keychain profile `Zaplr`), moves it to `website/public/download/`, regenerates `website/public/appcast.xml` with Sparkle's `generate_appcast` and then copies the DMG to `Zaplr.dmg`. A failed step leaves the download folder as it was, so the same version can be re-run.
4. Deploy the website.

</details>

## License

[MIT](LICENSE) © Romain Baumier
