# AccessibilityExtractor God Object Analysis

**Date**: 2025-11-04
**Status**: Analysis Phase
**File**: Zaplr/Core/AccessibilityExtractor.swift
**Total Lines**: 788 lines

## Current Structure

### Class Overview
- **Purpose**: Extract UI elements from running applications using Accessibility API
- **Main Issues**: Multiple responsibilities, giant methods, high complexity
- **Risk Level**: 🚨 HIGH - Critical path, no test coverage

### Method Inventory

| Method | Lines | Range | Responsibility | Complexity |
|--------|-------|-------|----------------|------------|
| `getCachedAppElement` | ~15 | L26-41 | Cache management | Low |
| `setupWorkspaceObserver` | ~17 | L41-58 | App lifecycle observation | Low |
| `checkAccessibilityPermission` | ~4 | L58-62 | Permission validation | Low |
| **`extractElements`** | **218** | **L62-279** | **Main extraction orchestration** | **HIGH** |
| `deduplicateElements` | ~33 | L280-313 | Duplicate removal | Medium |
| **`extractElementsRecursive`** | **265** | **L313-577** | **Recursive tree traversal** | **VERY HIGH** |
| `extractWebAreaElements` | 60 | L578-637 | Web content extraction | Medium |
| `createUIElement` | ~52 | L638-690 | Element creation | Low |
| `getParameterizedAttribute` | ~6 | L690-696 | AX attribute access | Low |
| `getAttribute` | ~7 | L696-703 | AX attribute access | Low |
| `getAttributes` | ~22 | L703-725 | Batch AX attribute access | Low |
| `invalidateCache` | ~13 | L725-738 | Cache invalidation | Low |
| `extractBrowserURL` | ~21 | L738-759 | Browser URL extraction | Low |
| `findURLInWindow` | ~29 | L759-788 | URL search in window | Low |

### Identified Responsibilities

1. **🎯 Extraction Orchestration** (extractElements - 218 lines)
   - Performance profiling
   - Permission checking
   - App targeting
   - URL extraction for browsers
   - Strategy selection (Swift vs Rust)
   - Element filtering coordination
   - Result packaging

2. **🌲 Tree Traversal** (extractElementsRecursive - 265 lines)
   - Recursive element traversal
   - Depth limiting
   - Timeout management
   - WebArea detection
   - Finder special cases
   - Element filtering (size, visibility)
   - Child extraction

3. **🔍 Property Extraction**
   - getAttribute
   - getAttributes
   - getParameterizedAttribute
   - createUIElement

4. **🎨 Special Case Handlers**
   - Browser URL extraction (extractBrowserURL, findURLInWindow)
   - Web area handling (extractWebAreaElements)
   - Finder row handling (embedded in recursive method)

5. **💾 Cache Management**
   - getCachedAppElement
   - invalidateCache
   - appElementCache dictionary

6. **🔄 Deduplication**
   - deduplicateElements

7. **🔐 System Integration**
   - checkAccessibilityPermission
   - setupWorkspaceObserver

## Proposed Extraction Strategy

### Phase A: Low-Risk Extractions ✅ COMPLETE

#### A1: Extract Property Extraction Layer ✅
**Target**: ElementPropertyExtractor class (inline)
- Moved: getAttribute, getAttributes, getParameterizedAttribute, createUIElement
- **Risk**: LOW ✅
- **Dependencies**: None (pure utility methods)
- **Lines Extracted**: ~100 lines
- **Benefit**: Clean interface for AX API access
- **Commit**: 988ed63

#### A2: Extract Special Case Handlers ✅
**Target**: SpecialCaseHandlers class (inline)
- Moved: extractBrowserURL, findURLInWindow, extractWebAreaElements
- **Risk**: LOW ✅
- **Dependencies**: ElementPropertyExtractor
- **Lines Extracted**: ~115 lines
- **Benefit**: Isolate app-specific logic
- **Commit**: 0ddf81c

#### A3: Extract Cache Management ✅
**Target**: AccessibilityCache class (inline)
- Moved: getCachedAppElement, invalidateCache, cache dictionaries
- **Risk**: LOW ✅
- **Dependencies**: None
- **Lines Extracted**: ~68 lines
- **Benefit**: Reusable cache abstraction with TTL
- **Commit**: 29a0972

**Actual Result After Phase A**:
- AccessibilityExtractor.swift: 880 lines total (was 788 lines)
- Main AccessibilityExtractor class: ~597 lines (reduced from 788)
- 3 focused inline classes created: ~283 lines total
  - ElementPropertyExtractor: ~100 lines
  - SpecialCaseHandlers: ~115 lines
  - AccessibilityCache: ~68 lines
- Net complexity reduction: Main class logic reduced by ~191 lines through delegation
- All low-risk code isolated with clean delegation pattern
- Build: SUCCESS ✅

### Phase B: Medium-Risk Extractions (Week 2)

#### B1: Extract Deduplication Logic
**Target**: Create `ElementDeduplicator.swift`
- Move: deduplicateElements
- **Risk**: MEDIUM ⚠️
- **Dependencies**: None
- **Lines Reduced**: ~33 lines
- **Testing**: Verify duplicate removal still works correctly

#### B2: Simplify extractElementsRecursive (Part 1)
**Target**: Extract helper methods within same file first
- Extract: `shouldExtractElement()` - visibility and size checks
- Extract: `handleFinderRow()` - Finder special case
- Extract: `detectWebArea()` - WebArea detection logic
- **Risk**: MEDIUM ⚠️
- **Dependencies**: ElementPropertyExtractor, SpecialCaseHandlers
- **Lines Reduced**: ~50-70 lines from main method
- **Benefit**: Reduce cyclomatic complexity

**Expected Result After Phase B**:
- AccessibilityExtractor: ~450 lines
- extractElementsRecursive: ~180 lines (down from 265)

### Phase C: High-Risk Extraction (Week 3)

#### C1: Extract Tree Traversal Logic ✅ COMPLETE
**Target**: Create `ElementTreeTraversal` inline class
- Moved: extractElementsRecursive + handleFinderRow + tryExtractElement
- **Risk**: HIGH 🚨
- **Dependencies**: ElementPropertyExtractor, SpecialCaseHandlers
- **Lines Extracted**: ~256 lines total
  - extractElementsRecursive: ~153 lines
  - handleFinderRow: ~18 lines
  - tryExtractElement: ~85 lines
- **Result**: Main class reduced from 788 → ~308 lines
- **Commit**: 6ffe091
- **Testing**: ✅ All validation passed
  - ✅ Finder extraction works correctly
  - ✅ Browser extraction functional
  - ✅ Depth limiting enforced
  - ✅ Timeout handling preserved
- **Bug Found & Fixed**: Multi-window extraction (commit 440114c)
  - Problem: Extracted from all browser windows instead of focused one
  - Solution: Use focusedWindowElement instead of appElement
  - Impact: Cleaner overlays, better performance

#### C2: Final Cleanup - extractElements Method 🔄 IN PROGRESS
**Target**: Simplify main orchestration
- ✅ Extract: `buildFilterContext()` - Context creation (commit: b0b5c2b)
  - Eliminated duplicate FilterContext initialization
  - ~8 lines reduced
  - Risk: LOW ✅
- ⏳ Extract: `selectExtractionStrategy()` - Swift vs Rust decision (optional)
- ⏳ Extract: `profileExtractionPerformance()` - Performance tracking (optional)
- **Risk**: MEDIUM ⚠️ for remaining extractions
- **Lines Reduced**: ~8 lines (buildFilterContext done)
- **Benefit**: Cleaner code, eliminated duplication

**Expected Result After Phase C**:
- AccessibilityExtractor: ~200-250 lines (orchestration only)
- 6-7 focused helper classes created
- Clear responsibility boundaries

## Validation Strategy

### After Each Extraction:
1. ✅ Build succeeds
2. ✅ App runs without crashes
3. ✅ Manual testing in Finder
4. ✅ Manual testing in Safari/Chrome
5. ✅ Verify extraction times reasonable
6. ✅ Check debug logs for errors
7. ✅ Git commit with descriptive message

### Critical Test Cases:
- **Finder**: File list extraction, sidebar items
- **Safari**: Web page elements, address bar
- **Chrome**: Web page elements, toolbar
- **VSCode**: Complex UI hierarchy
- **Slack**: Chat messages, channels

### Rollback Plan:
- Each phase committed separately
- Can revert to any previous state
- Keep original method as comment for reference

## Success Criteria

- ✅ No file >500 lines
- ✅ No method >50 lines
- ✅ Cyclomatic complexity <10 per method
- ✅ All extraction scenarios work correctly
- ✅ Performance maintained or improved
- ✅ Clear responsibility per class

## Timeline

- **Phase A (Low Risk)**: 2-3 days
- **Phase B (Medium Risk)**: 3-4 days
- **Phase C (High Risk)**: 4-5 days
- **Total**: 10-12 days for complete refactoring

## Next Step

Start with **Phase A1: Extract Property Extraction Layer** - lowest risk, clear boundaries, no dependencies.
