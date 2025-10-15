# Architecture

## Overview

EKLR uses a hybrid "lazy + aggressive cache" architecture for optimal performance.

## Component Diagram

```
┌─────────────────┐
│  HotkeyManager  │ ← Carbon API (global hotkey)
└────────┬────────┘
         │ onHotkeyPressed
         ↓
┌─────────────────────┐
│ AccessibilityExtractor│ ← AXUIElement API
│  - Cache (5s TTL)    │
│  - Timeout (200ms)   │
└────────┬────────────┘
         │ [UIElement]
         ↓
┌─────────────────────┐
│   FuzzyMatcher      │ ← fzf-like algorithm
│  - Thread: async    │
│  - Target: <16ms    │
└────────┬────────────┘
         │ [MatchResult]
         ↓
┌─────────────────────┐
│ OverlayWindowController │ ← SwiftUI + Combine
│  - SearchView       │
│  - ResultsList      │
└────────┬────────────┘
         │ visual feedback
         ↓
┌─────────────────────┐
│ HighlightRenderer   │ ← Metal
│  - Borders          │
│  - Connection lines │
└─────────────────────┘
```

## Data Flow

1. **Hotkey Press** → HotkeyManager fires callback
2. **Check Cache** → AccessibilityExtractor checks window cache
3. **Extract Elements** (if cache miss) → AXUIElement traversal with 200ms timeout
4. **Show Overlay** → OverlayWindow appears immediately
5. **User Types** → FuzzyMatcher runs on background thread
6. **Update UI** → SwiftUI updates results list (reactive via Combine)
7. **Render Highlights** → Metal draws borders + connection lines
8. **Selection** → AXUIElementPerformAction clicks element

## Threading Model

- **Main Thread**: UI updates, user interaction
- **Background Thread**: Fuzzy matching (DispatchQueue)
- **Async Tasks**: Element extraction (Swift Concurrency)

## Caching Strategy

**Cache Key**: `"<pid>-<bundleIdentifier>"`
**TTL**: 5 seconds
**Invalidation**: On application switch (NSWorkspace notification)

## Performance Optimizations

1. **Extraction**
   - Skip hidden/disabled elements early
   - 200ms timeout with partial results
   - Cache hit avoids re-extraction

2. **Matching**
   - Top-N limit (50) with early exit
   - Pre-computed lowercase strings
   - Bonus scoring: consecutive, start, camelCase

3. **Rendering**
   - Metal for GPU-accelerated drawing
   - Reusable command buffers
   - 60fps throttle (16ms/frame max)

## Error Handling

**AccessibilityError types:**
- `.permissionDenied` → Show error view with system prefs button
- `.noFocusedApp` → Show retry message
- `.extractionTimeout` → Return partial results

**Click failures:**
- Retry once after 50ms
- Show notification if both fail
