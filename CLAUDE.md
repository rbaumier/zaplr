# Zaplr

macOS menu bar app for keyboard-driven element selection via Accessibility APIs. Swift + Rust hybrid.

- Build: `bash build.sh` (builds Rust → Swift → DMG → signs → deploys to /Applications)
- Tests: `xcodebuild test -scheme Zaplr -destination 'platform=macOS'`
- Rust tests: `cd Zaplr/Rust && cargo test`
- NEVER commit unless explicitly asked

## Architecture

```
Hotkey → ExtractionCoordinator → AccessibilityExtractor (AX tree traversal)
       → ElementFilterEngine (strategy pattern: Finder, Browser, Google)
       → ElementSearchService (fuzzy match via Rust)
       → HighlightCoordinator → Rust StateMachine (state diffs)
       → HighlightRenderer (Metal borders + CATextLayer labels)
       → ClickHandler (AXPerformAction / CGEvent)
```

### Swift (Zaplr/)
- `Core/` — UIElement, Extraction, ElementFilter, AXRole/AXAttribute enums, HotkeyManager
- `Services/` — ClickHandler, ElementSearchService, HighlightCoordinator, KeyboardEventRouter
- `Rendering/` — HighlightRenderer (Metal), Shaders.metal
- `UI/` — OverlayWindow (NSPanel + SearchView), Preferences, License

### Rust (Zaplr/Rust/)
Bridge via `swift-bridge` crate → `libzaplr.dylib`. Swift wrappers in `RustBridge.swift`, `StateMachine.swift`.
- `extractor/fuzzy_matcher.rs` — SkimV2 + Damerau-Levenshtein fuzzy matching
- `extractor/label_placement.rs` — greedy placement with spatial grid collision detection
- `state/mod.rs` — State + StateDiff reducer (FullRender, UpdateSelection, Hide)
- `spatial_navigation.rs` — AABB + angle-based arrow key navigation

## Key Patterns

- **Strategy pattern** for element filtering (`ElementFilterStrategy` protocol)
- **Rust StateMachine** is source of truth for UI state, returns `StateDiff` diffs
- **Two-phase rendering**: sync Metal borders, then async Rust label placement + CATextLayer
- **Immutable updates**: `Highlight.withSelectionStyle()` returns new instance
- **Dual cache** per FilterMode (.all/.input) in ElementSearchService
- **Batch AX fetching**: `AXUIElementCopyMultipleAttributeValues` (single IPC call)

## Conventions

- Swift: PascalCase files matching main type. Rust: snake_case modules
- `UIElement.source` tracks `.swift(AXUIElement)` vs `.rust` origin
- AX constants wrapped in type-safe enums (`AXRole`, `AXAttribute`)
- Skips `AXSecureTextField` (password fields)
- Metal: on-demand rendering (`isPaused=true`)
- Max AX tree recursion depth: 20. Element cache TTL: 5s

## Deploy

Sparkle auto-updates. `SUFeedURL` = `https://zaplr.app/appcast.xml`. EdDSA signed DMGs.
Version from `MARKETING_VERSION` Xcode build setting. Notarize with `NOTARIZE=1 bash build.sh`.

## Lessons Learned

- **SourceKit diagnostics are noise for multi-file Swift projects** — reports "Cannot find X in scope" for types in other files. Only `bash build.sh` is the source of truth for compile errors.
- **Never use `replace_all` when the search string appears in both call sites and declarations** — e.g. replacing `getAttribute(element:` also corrupts `func getAttribute(element:`. Use targeted edits instead.
- **Chrome AX frames for inline wrapped elements are bounding boxes** — multi-line `<a>` links get a frame covering all text lines including surrounding non-link text. `AXBoundsForRange`/`AXNumberOfCharacters` return nil in Chrome. Click at top-right of bbox (always on link's first line) instead of center (may land on non-link text).
