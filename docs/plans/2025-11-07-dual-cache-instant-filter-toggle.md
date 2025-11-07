# Dual Cache for Instant Filter Mode Toggle

**Date:** 2025-11-07
**Status:** Design Approved
**Priority:** Performance (instant toggle required)

## Problem

When toggling from `.all` to `.input` filter mode (Opt+I), there is a 1 second delay because:
1. `toggleInputFilterMode()` calls `rescan()`
2. `rescan()` invalidates the cache with `searchService.invalidateCache()`
3. Full extraction (~1 second) is performed even though we just need to filter existing elements

## Solution: Dual Cache Architecture

Maintain two separate caches in `ElementSearchService`:
- `cachedElementsAll`: Elements extracted in `.all` mode
- `cachedElementsInput`: Elements extracted in `.input` mode
- `allElements`: Pointer to active cache based on current `filterMode`

### Performance Goal
- **First toggle:** ~1 second (extraction required)
- **Subsequent toggles:** Instant (<10ms) - cache hit

## Architecture

### ElementSearchService Changes

```swift
class ElementSearchService {
    // Separate caches per mode
    private var cachedElementsAll: [UIElement] = []
    private var cachedElementsInput: [UIElement] = []

    // Active cache pointer
    var allElements: [UIElement] = []
    var shortcutStartIndex: Int = 0

    /// Extract and cache elements for given filter mode
    func extractAndFilter(targetApp, filterMode) async -> Result<...> {
        let result = await coordinator.extractAndFilter(targetApp, filterMode)

        if case .success(let filtered) = result {
            let elements = filtered.elements

            // Save to appropriate cache
            if filterMode == .all {
                cachedElementsAll = elements
                allElements = cachedElementsAll
            } else {
                cachedElementsInput = elements
                allElements = cachedElementsInput
            }

            shortcutStartIndex = filtered.startIndex
        }

        return result
    }

    /// Switch to filter mode using cache if available
    /// Returns true if cache hit (instant), false if extraction needed
    func switchToFilterMode(_ mode: FilterMode) -> Bool {
        if mode == .all && !cachedElementsAll.isEmpty {
            allElements = cachedElementsAll
            return true  // Cache hit
        } else if mode == .input && !cachedElementsInput.isEmpty {
            allElements = cachedElementsInput
            return true  // Cache hit
        }

        // Cache miss - clear allElements to prevent flash
        allElements = []
        return false
    }

    /// Invalidate both caches (app change, manual rescan)
    func invalidateCache() {
        cachedElementsAll = []
        cachedElementsInput = []
        allElements = []
    }
}
```

### OverlayWindow Changes

#### toggleInputFilterMode()
```swift
func toggleInputFilterMode() {
    // Guard: already in input mode
    if filterMode == .input {
        debugLog("🔍 Already in input mode - ignoring toggle")
        return
    }

    filterMode = .input
    highlightCoordinator.hide()

    // CRITICAL: Clear allElements before attempting switch
    // This prevents flash if cache miss triggers publisher
    searchService.allElements = []

    // Try instant cache switch
    if searchService.switchToFilterMode(.input) {
        // Cache hit - instant!
        debugLog("⚡ Filter mode switched instantly (cache hit)")
        updateResults()
    } else {
        // Cache miss - extraction needed
        debugLog("🔄 Filter mode requires extraction (cache miss)")
        rescan()
    }
}
```

#### rescan()
```swift
func rescan() {
    guard isVisible else { return }

    debugLog("🔄 rescan() called - preserving search query: '\(searchQuery)'")

    EventLogger.shared.log(.rescanRequested(preservedQuery: searchQuery))
    isLoading = true

    // REMOVED: searchService.invalidateCache()
    // Cache is preserved - extraction will update the appropriate cache

    let targetForRescan = currentTargetApp

    guard targetForRescan != nil else {
        debugLog("⚠️ No target app available for rescan!")
        isLoading = false
        return
    }

    debugLog("🎯 Rescanning app: \(targetForRescan?.bundleIdentifier ?? "unknown")")

    Task {
        // Extract with current filterMode - updates appropriate cache
        let result = await searchService.extractAndFilter(
            targetApp: targetForRescan,
            filterMode: filterMode
        )

        await MainActor.run {
            isLoading = false

            switch result {
            case .success(_):
                self.currentError = nil
                // searchService already updated cache and allElements
                self.updateResults()

            case .failure(let error):
                self.currentError = error
            }
        }
    }
}
```

#### Manual rescan (Cmd+Opt+Ctrl+Shift+R)
Keep existing behavior - invalidate BOTH caches:
```swift
overlay.rescan()  // Called from KeyboardEventRouter
// rescan() will call searchService.extractAndFilter() which refills cache
```

## Flash Prevention Strategy

### Critical Points Where Flash Could Occur

1. **toggleInputFilterMode() - Cache Miss Path**
   - Clear `allElements = []` BEFORE switching
   - Hide highlights immediately
   - When `searchQuery = ""` triggers publisher, `updateResults()` sees empty allElements → no flash

2. **toggleInputFilterMode() - Cache Hit Path**
   - `switchToFilterMode()` atomically switches `allElements` pointer
   - `updateResults()` called immediately with correct cache
   - No intermediate state with wrong elements

3. **prepareOverlayShow()**
   - Already fixed: Clear `allElements = []` before `searchQuery = ""`
   - Publisher sees empty elements → no flash

4. **Publisher $searchQuery**
   - Debounced 10ms
   - Always finds either: empty `allElements` (safe) or correct cache (safe)
   - Never sees mismatched filterMode + allElements

### Test Scenarios for Flash

| Scenario | Expected Behavior | Flash Risk |
|----------|------------------|------------|
| Opt+Z → Opt+I (first time) | Delay but no flash | MEDIUM - allElements cleared before extraction |
| Opt+Z → Opt+I (cached) | Instant, no flash | LOW - atomic cache switch |
| Opt+Z → Esc → Opt+I | Instant if cached | LOW - allElements cleared in prepareOverlayShow |
| Opt+I (when already input) | No-op | NONE - guard prevents execution |

## Cache Invalidation Rules

| Event | Action | Rationale |
|-------|--------|-----------|
| App changed | Invalidate both caches | Different element tree |
| Manual rescan (Cmd+Opt+Ctrl+Shift+R) | Invalidate both caches | User requested fresh data |
| Toggle filter mode | **Keep caches** | Same app, different view |
| Overlay hide → show same app | Keep caches | Reuse extraction |

## Memory Impact

- Cache size: ~100-200 elements per mode
- Memory per element: ~200 bytes (frame, title, role, etc.)
- Total overhead: ~40-80 KB (negligible)

## Testing Plan

### Manual Testing
1. Opt+Z → Opt+I (first time) → Verify delay ~1s, no flash
2. Opt+I again → Verify instant, no flash
3. Opt+Z → Esc → Opt+I → Verify instant (if cached), no flash
4. Change app → Opt+I → Verify extraction happens (cache invalidated)
5. Manual rescan → Verify both caches cleared

### Performance Metrics
- Measure toggle time with cache hit: should be <10ms
- Measure toggle time with cache miss: ~1s (unchanged)
- Verify no memory leaks with repeated toggles

## Implementation Checklist

- [ ] Add `cachedElementsAll` and `cachedElementsInput` to ElementSearchService
- [ ] Implement `switchToFilterMode()` with cache lookup
- [ ] Update `extractAndFilter()` to save to appropriate cache
- [ ] Modify `toggleInputFilterMode()` to use cache switching
- [ ] Remove cache invalidation from `rescan()`
- [ ] Update `invalidateCache()` to clear both caches
- [ ] Clear `allElements` before cache switch to prevent flash
- [ ] Test all flash scenarios
- [ ] Verify performance improvements
- [ ] Test cache invalidation on app change

## Success Criteria

✅ Opt+I toggle is instant (<10ms) when cache exists
✅ No flash in any toggle scenario
✅ First toggle still works (extraction happens)
✅ Cache invalidates correctly on app change
✅ Manual rescan clears both caches
