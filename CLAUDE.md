# Zaplr

macOS menu bar app for keyboard-driven element selection via Accessibility APIs. Swift + Rust hybrid.

- Build: `bash build.sh` (builds Rust → Swift → DMG → signs → deploys to /Applications)
- Tests: `xcodebuild test -scheme Zaplr -destination 'platform=macOS'`
- Rust tests: `cd Zaplr/Rust && cargo test`
- NEVER commit unless explicitly asked

## Architecture

```
HotkeyManager (Carbon hotkeys + ⌘, event tap) → AppDelegate
  → OverlayController (search panel, results, selection, key handling)
      → ElementExtractor (AX tree walk, 5 s cache) → ElementFactory / WebAreaExtractor / GoogleSearchFilter
      → Rust.search / Rust.neighbor (fuzzy search, spatial navigation)
      → HighlightOverlay (CAShapeLayer boxes, labels placed by Rust)
      → ClickHandler (AXPress / CGEvent clicks, AX focus)
```

### Swift (Zaplr/)
- `Core/` — `AX` (all AX reads), `UIElement`, extraction (`ElementExtractor`, `ElementFactory`, `WebAreaExtractor`, `GoogleSearchFilter`), `HotkeyManager`, `LicenseManager`, `Logger`
- `Services/` — `ClickHandler`
- `Rendering/` — `HighlightOverlay`, `HighlightLabels` (which label each box gets)
- `UI/` — `OverlayController`, `SearchView`, preferences, license views, menu bar

### Rust (Zaplr/Rust/)
Bridge via `swift-bridge` → `libzaplr.dylib`; generated Swift in `Zaplr/Generated/`; the only Swift callers go through `enum Rust` in `RustBridge.swift`.
- `search.rs` — SkimV2 + Damerau-Levenshtein fuzzy matching, contextual search
- `label_placement.rs` — greedy placement with spatial grid collision detection
- `spatial_navigation.rs` — AABB + angle-based arrow key navigation
- `bridge.rs` — the only FFI surface

## Key Patterns

- **Selection state lives in `OverlayController`**; `HighlightOverlay` only restyles boxes on selection
- **Two-phase rendering**: boxes synchronously, then labels after async Rust placement
- **Extraction off the main thread**: `ElementExtractor.extract` runs in a detached task
- **Batch AX fetching**: `AX.attributes` uses `AXUIElementCopyMultipleAttributeValues` (single IPC call)
- **Filter mode** (`.all`/`.input`) is applied to the extracted elements, so switching never re-walks the tree

## Conventions

- Swift: PascalCase files matching main type. Rust: snake_case modules
- AX roles/attributes are plain strings (`"AXButton"`) or the SDK's `kAX…Attribute` constants
- Skips `AXSecureTextField` (password fields)
- Max AX tree recursion depth: 20. Element cache TTL: 5s
- Xcode project lists files explicitly: adding/removing a `.swift` file needs a `project.pbxproj` update

## Deploy

Sparkle auto-updates. `SUFeedURL` = `https://zaplr.app/appcast.xml`. EdDSA signed DMGs.
Version from `MARKETING_VERSION` Xcode build setting. Notarize with `NOTARIZE=1 bash build.sh`.

## Lessons Learned

- **SourceKit diagnostics are noise for multi-file Swift projects** — reports "Cannot find X in scope" for types in other files. Only `bash build.sh` is the source of truth for compile errors.
- **Never use `replace_all` when the search string appears in both call sites and declarations** — e.g. replacing `getAttribute(element:` also corrupts `func getAttribute(element:`. Use targeted edits instead.
- **Chrome AX frames for inline wrapped elements are bounding boxes** — multi-line `<a>` links get a frame covering all text lines including surrounding non-link text. `AXBoundsForRange`/`AXNumberOfCharacters` return nil in Chrome. Click at top-right of bbox (always on link's first line) instead of center (may land on non-link text).
