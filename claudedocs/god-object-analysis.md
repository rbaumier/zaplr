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

### Phase A: Low-Risk Extractions (Week 1)

#### A1: Extract Property Extraction Layer
**Target**: Create `ElementPropertyExtractor.swift`
- Move: getAttribute, getAttributes, getParameterizedAttribute, createUIElement
- **Risk**: LOW ✅
- **Dependencies**: None (pure utility methods)
- **Lines Reduced**: ~87 lines
- **Benefit**: Clean interface for AX API access

#### A2: Extract Special Case Handlers
**Target**: Create `SpecialCaseHandlers.swift`
- Move: extractBrowserURL, findURLInWindow, extractWebAreaElements
- **Risk**: LOW ✅
- **Dependencies**: ElementPropertyExtractor
- **Lines Reduced**: ~110 lines
- **Benefit**: Isolate app-specific logic

#### A3: Extract Cache Management
**Target**: Create `AccessibilityCache.swift`
- Move: getCachedAppElement, invalidateCache, appElementCache
- **Risk**: LOW ✅
- **Dependencies**: None
- **Lines Reduced**: ~28 lines
- **Benefit**: Reusable cache abstraction

**Expected Result After Phase A**:
- AccessibilityExtractor: ~563 lines (down from 788)
- 3 new focused files created
- All low-risk code isolated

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

#### C1: Extract Tree Traversal Logic
**Target**: Create `ElementTreeTraversal.swift`
- Move: extractElementsRecursive + helpers
- **Risk**: HIGH 🚨
- **Dependencies**: ElementPropertyExtractor, SpecialCaseHandlers
- **Lines Reduced**: ~180-200 lines
- **Testing**: Comprehensive testing required
- **Validation**:
  - Finder extraction works correctly
  - Browser extraction works correctly
  - Depth limiting still enforced
  - Timeout handling preserved

#### C2: Final Cleanup - extractElements Method
**Target**: Simplify main orchestration
- Extract: `selectExtractionStrategy()` - Swift vs Rust decision
- Extract: `buildFilterContext()` - Context creation
- Extract: `profileExtractionPerformance()` - Performance tracking
- **Risk**: MEDIUM ⚠️
- **Lines Reduced**: ~50-70 lines
- **Benefit**: Clear separation of concerns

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
