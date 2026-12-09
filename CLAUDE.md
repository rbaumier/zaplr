# Zaplr

macOS menu bar app for keyboard-driven element selection via Accessibility APIs. Swift + Rust hybrid.

- Build: `bash build.sh [BUILD_SETTING=value …]` (dev: incremental build → installs to /Applications; `RELEASE=1` adds clean build, version-bump checks (build number, existing DMG) → sign → DMG in `build/` → notarize → move to `website/public/download/` → `generate_appcast` → copy to `Zaplr.dmg`; a failure leaves the download folder unchanged)
- Xcode builds the Rust dylib itself: the "Build Rust Library" phase runs `cargo build --release --target aarch64-apple-darwin` every build into its own target dir, `$OBJROOT/cargo` (cargo from `$CARGO_HOME/bin` or `~/.cargo/bin`, `/opt/homebrew/bin`, `/usr/local/bin`, then `PATH`) and copies `libzaplr.dylib` to `Zaplr/Frameworks/` only when it changed (an unchanged copy would relink the app). Apple silicon only
- Tests: `xcodebuild test -scheme Zaplr -destination 'platform=macOS'`
- Rust tests: `cd Zaplr/Rust && cargo test`
- NEVER commit unless explicitly asked

## Architecture

```
HotkeyManager (Carbon hotkeys) → AppDelegate
  → OverlayController (search panel, results, selection, key handling)
      → ElementExtractor (stateless AX tree walk) → ElementFactory / WebAreaExtractor / GoogleSearchFilter
      → Rust.SearchIndex (built once per element list) / Rust.neighbor (fuzzy search, spatial navigation)
      → HighlightOverlay (CAShapeLayer boxes, labels placed by Rust)
      → ClickHandler (AXPress / AXShowMenu / CGEvent clicks, AX focus; async, off the main thread)
```

### Swift (Zaplr/)
- `Core/` — `AX` (all AX reads), `UIElement`, extraction (`ElementExtractor`, `ElementFactory`, `WebAreaExtractor`, `GoogleSearchFilter`, `Browsers`), `HotkeyManager`, `Logger`
- `Services/` — `ClickHandler`
- `Rendering/` — `HighlightOverlay`, `HighlightLabels` (which label each box gets)
- `UI/` — `OverlayController`, `OverlayContentView` (panel UI), preferences, menu bar

### Rust (Zaplr/Rust/)
Bridge via `swift-bridge` → `libzaplr.dylib`; generated Swift in `Zaplr/Generated/`; the only Swift callers go through `enum Rust` in `RustBridge.swift`.
- `search.rs` — SkimV2 + Damerau-Levenshtein fuzzy matching; "a b" searches "b" near the best match for "a", else the whole query (no remembered context)
- `label_placement.rs` — greedy placement with spatial grid collision detection
- `spatial_navigation.rs` — AABB + angle-based arrow key navigation
- `bridge.rs` — the only FFI surface

## Key Patterns

- **Selection state lives in `OverlayController`**; `HighlightOverlay` only restyles boxes on selection
- **Two-phase rendering**: boxes synchronously, then labels after async Rust placement
- **Extraction off the main thread**: `ElementExtractor`'s APIs are `nonisolated`; `OverlayController` calls `extract` from its one call site off the main actor, and a DEBUG `dispatchPrecondition(condition: .notOnQueue(.main))` at the entry enforces it
- **Target window**: `ElementExtractor.targetWindow(of:)` (focused window, else main, else first) is the one rule, for extraction and for panel placement
- **`UIElement.frame` is the visible frame**: extraction clips it to the web area, scroll areas and window; there is no second frame field
- **Clicks are async and off the main thread**: `ClickHandler.click(_:type:bundleIdentifier:allElements:)` (`nonisolated async -> Bool`) and `ClickHandler.focus(_:)` (`nonisolated async`) do their AX calls, the activation wait (async polling) and event posting off the main thread. `click` returning `false` means nothing happened, and the overlay beeps; `focus` (Escape) never beeps. Return on a text input succeeds only when the element itself takes focus, else it is clicked; the focus-settable-ancestor fallback is `focus(_:)`'s alone
- **Hiding the overlay**: `OverlayController.hide(reactivatingTarget:)`. `true` on Escape and after a Zaplr click, scroll or swipe (the target gets focus back); `false` when the app resigns active, on an outside click, when another Zaplr window becomes key, and before Settings or Sparkle's "Check for Updates…" (Zaplr activates instead). Outside events go through `hide(afterOutside:)`: scroll/swipe reactivate the target at once; after a click, if Zaplr is still active 250 ms later (menu-bar extra, middle click: no app activated), the target is reactivated, unless ⌥Z reopened the overlay meanwhile
- **Escape cancels**: it focuses the selected element only if the user moved the selection (arrows) or typed a non-empty query since the last results update; otherwise it only hides
- **Empty query**: a query is empty iff it holds only Unicode whitespace (Swift `trimmingCharacters(in: .whitespacesAndNewlines).isEmpty`, Rust `char::is_whitespace`, which also splits words, U+3000 included); an empty query shows every element
- **Batch AX fetching**: `AX.attributes` uses `AXUIElementCopyMultipleAttributeValues` (single IPC call)
- **Filter mode** (`.all`/`.input`) is applied to the extracted elements, so switching never re-walks the tree
- **Hotkeys**: two global Carbon hotkeys (`.trigger` ⌥Z, `.inputFilter` ⌥I); ⌥Z while visible rescans (in input-only mode it switches back to all, without rescanning). A binding (`KeyBinding`) is read/written only through `Hotkey.binding`/`storedBinding`/`save`. The defaults follow the keyboard layout (the keys typing Z and I on the current layout, else on the user's Latin layout, e.g. AZERTY under Russian, else the ANSI keys), and `HotkeyManager` re-registers on every input source change. One validity rule, `Hotkey.rejection(for:)` (⌃ or ⌥ required, not an enabled macOS shortcut), gates both recording and stored bindings: a stored binding it refuses falls back to the default. `HotkeyManager` is `@Observable`, injected into Settings with `.environment`, and publishes what it registered (`bindings`) and what macOS refused (`refused`, in practice two Zaplr hotkeys on one key); Settings shows only those. Recording suspends all hotkeys and stops when Settings resigns key or Zaplr resigns active; `rebind` rejects what `rejection(for:)` refuses (enabled shortcuts come from `CopySymbolicHotKeys`, declared in `BridgingHeader.h`) and another Zaplr hotkey's combination. `RegisterEventHotKey` accepts combinations other apps hold
- **Warm-up**: Zaplr's first AX message to an app costs up to ~100 ms; `OverlayController` sends one (`ElementExtractor.warmUp`, off the main thread) when an app activates and at launch for the frontmost one, so the hotkey never pays it
- **Web targets come from the search predicates only**: a scan for clickable divs (AXPress on unknown roles, button-like DOM classes) found nothing the predicates missed on any measured page and cost 30–65 % of web extraction; it was removed
- **Logging**: `debugLog` writes at `.debug` (memory only; `log stream --level debug`); each scan logs how long after the hotkey its boxes showed

## Conventions

- Swift: PascalCase files matching main type. Rust: snake_case modules
- AX roles/attributes are plain strings (`"AXButton"`) or the SDK's `kAX…Attribute` constants
- Skips `AXSecureTextField` (password fields)
- Max AX tree recursion depth: 20. Extraction deadline: 5 s. AX messaging timeout: 1.5 s global, up to 5 s on web areas but never past the extraction deadline. Element kinds come from one classifier, `ElementKind` (UIElement.swift). The role checks left elsewhere are about something else than what a target is: the tree's structure (pruned roles, scroll/web-area clipping, table and Finder rows in `ElementExtractor`), exclusions and title sources (`ElementFactory`: list markers, static texts, labels), unlabelled images (`HighlightLabels`), Google result links (`GoogleSearchFilter`) and click mechanics (`ClickHandler`: Finder double-click roles, the wrapped-link click point). An unknown role with a settable value is a text input only inside editable content (`AXEditableAncestor`): Chromium reports a settable value and a text range on every node
- A target app that does not answer the target-window read, the window's own read or a web area's first predicate query (`.cannotComplete`) makes extraction fail with `.notResponding`, not an empty result. On first launch, an untrusted Zaplr calls `AXIsProcessTrustedWithOptions` with the prompt (skipped in the test host)
- AX frames are global (top-left of `NSScreen.screens[0]`); convert only through `AX.flipped` / `HighlightOverlay.screenLocal`
- Xcode syncs `Zaplr/{Core,Services,UI,Rendering,Generated}` and `ZaplrTests` with the file system (no `project.pbxproj` edit for files there); `Zaplr/*.swift` and `Zaplr/Rust/RustBridge.swift` are listed explicitly (a synced `Zaplr/` would bundle the Rust sources and `target/`)

## Deploy

Sparkle auto-updates (pinned in the committed `Package.resolved`). `SUFeedURL` = `https://zaplr.app/appcast.xml`. EdDSA signed DMGs; the appcast is generated by Sparkle's `generate_appcast` from `website/public/download/`, the key exported with `generate_keys -x .sparkle-keys/sparkle_private_key` (tools in `build/SourcePackages/artifacts/sparkle/Sparkle/bin/`).
Contributors outside the dev team sign ad hoc: `bash build.sh DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=-`.
Sparkle compares `CFBundleVersion` = `CURRENT_PROJECT_VERSION` (bump it every release); `MARKETING_VERSION` is the display version.
Release: `RELEASE=1 CODE_SIGN_IDENTITY="Developer ID Application: …" bash build.sh`. ⌘, is the Settings menu command's key equivalent (no event tap).

## Lessons Learned

- **SourceKit diagnostics are noise for multi-file Swift projects** — reports "Cannot find X in scope" for types in other files. Only `xcodebuild` is the source of truth for compile errors.
- **Never use `replace_all` when the search string appears in both call sites and declarations** — e.g. replacing `getAttribute(element:` also corrupts `func getAttribute(element:`. Use targeted edits instead.
- **Chrome AX frames for inline wrapped elements are bounding boxes** — multi-line `<a>` links get a frame covering all text lines including surrounding non-link text. `AXBoundsForRange`/`AXNumberOfCharacters` return nil in Chrome. Click at top-right of bbox (always on link's first line) instead of center (may land on non-link text).
