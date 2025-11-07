# ADR 001: Overlay & Highlight System Refactor

## Status
Implemented (2025-11-07)

## Context

Code review identified critical bugs and architectural issues in the overlay and highlight rendering system:

1. **Critical Bug**: Double-update in `moveSelectionSpatial()` causing navigation failures
   - `selectedIndex` was set twice: once directly, once via `updateSelection()`
   - Led to inconsistent state and broken arrow key navigation

2. **Performance Issue**: Full Metal redraw on selection changes
   - `updateSelectionStyle()` called `setNeedsDisplay()` on entire view
   - Redraws all highlights when only 2 changed colors

3. **Code Quality Issues**:
   - Excessive debug comments (CRITICAL, INSTANT) indicating fragile code
   - FPS monitoring in production builds
   - Verbose validation code (18 lines for checking 5 values)
   - Premature buffer pool optimization (35 lines for 2-3ms)

4. **Architecture Issues**:
   - Mixed rendering paradigms (Metal + CALayer + CAShapeLayer)
   - State duplication (`selectedIndex` in 3 places)
   - Complex coordinate conversions without abstraction
   - `@Published` confusion after manual publisher removal

## Decision

Implement incremental refactoring prioritizing critical fixes and documentation:

### Immediate Fixes (Tasks 1-3)
1. **Fix double-update bug**: Remove duplicate `selectedIndex` assignment, consolidate to `updateSelection()`
2. **Document Metal performance issue**: Add comments explaining full redraw problem and future optimization path
3. **Clarify @Published usage**: Document why each property needs @Published for SwiftUI bindings

### Code Quality Improvements (Tasks 4-7)
4. **Document buffer pool**: Add TODO for profiling, note complexity vs. gain
5. **Clean debug comments**: Replace CRITICAL/INSTANT with calm explanations
6. **Move FPS to debug**: Wrap monitoring in `#if DEBUG`
7. **Simplify validation**: Extract to `isValidSize()` and `isValidPosition()` helpers

### Documentation (Tasks 8-10)
8. **Coordinate conversion**: Add TODO for `CoordinateConverter` class, improve comments
9. **State duplication**: Add WARNING comments documenting duplication and Rust migration plan
10. **Architecture Decision Record**: This document

## Rationale

**Why incremental approach?**
- Critical bugs must be fixed immediately
- Large refactors risk introducing new bugs
- Documentation preserves knowledge for future work

**Why document vs. fix premature optimizations?**
- Buffer pool may or may not be needed (needs profiling)
- Metal rendering requires architectural decision (all Metal vs. all CALayer)
- YAGNI principle: don't remove until proven unnecessary

**Why not consolidate state now?**
- Rust StateMachine exists but not fully integrated
- State consolidation is separate architectural effort
- Documenting duplication enables informed future decision

## Consequences

### Positive
- ✅ Navigation bugs fixed immediately
- ✅ Code more maintainable (cleaner comments, helpers)
- ✅ Clear path for future optimizations
- ✅ Technical debt documented for planning
- ✅ All changes tested and verified working

### Negative
- ⚠️ Still have mixed rendering paradigms (Metal + CALayer) - deferred to future
- ⚠️ Full Metal redraw remains inefficient - documented for future optimization
- ⚠️ State duplication remains - planned for Rust StateMachine migration
- ⚠️ Coordinate conversion still manual - planned for CoordinateConverter utility

### Technical Debt Items
1. **Implement differential Metal rendering** to avoid full redraws
2. **Consolidate to single rendering system** (all Metal or all CALayer)
3. **Move state to Rust StateMachine** (single source of truth)
4. **Create CoordinateConverter utility** for AX ↔ NSScreen conversions
5. **Profile and evaluate buffer pool** - remove if not measurably faster

## Implementation Summary

All 10 tasks completed in single session:

| Task | Type | Lines Changed | Result |
|------|------|---------------|--------|
| 1. Fix double-update | Bug Fix | -1 line, +1 line | Navigation working |
| 2. Document Metal redraw | Documentation | +9 lines | Future optimization path clear |
| 3. Clarify @Published | Documentation | +7 lines | SwiftUI binding usage clear |
| 4. Document buffer pool | Documentation | +3 lines | Profiling TODO added |
| 5. Clean debug comments | Refactor | -10 lines, +7 lines | Professional tone |
| 6. FPS to debug only | Refactor | +4 lines | Production code clean |
| 7. Simplify validation | Refactor | -18 lines, +20 lines | Helper functions added |
| 8. Document coordinates | Documentation | +10 lines | CoordinateConverter planned |
| 9. Document state duplication | Documentation | +9 lines | Rust migration path clear |
| 10. ADR | Documentation | New file | Decision recorded |

**Total**: 9 commits, all builds passing, no regressions detected.

## Future Work

### High Priority
- [ ] Implement differential Metal rendering (performance improvement)
- [ ] Fix: Metal rendering currently redraws everything on selection change

### Medium Priority
- [ ] Create CoordinateConverter utility class
- [ ] Separate SearchInputWindowController into smaller classes (602 lines → 3-4 classes)

### Low Priority (Measure First)
- [ ] Profile buffer pool optimization - remove if not measurably faster
- [ ] Evaluate unified rendering approach (Metal vs CALayer)

### Long Term
- [ ] Migrate state to Rust StateMachine (single source of truth)
- [ ] Implement proper MVI pattern with Rust state machine
- [ ] Simplify async label placement (currently 120 lines for < 20 labels)

## References

- Original code review: `docs/code-review-overlay-highlight.md`
- Implementation plan: `docs/plans/2025-11-07-overlay-highlight-refactor.md`
- Git commits: `5edaba0` through `39d65ee`

## Notes

This refactor demonstrates YAGNI and incremental improvement:
- Fix what's broken (double-update bug)
- Document what's complex (coordinate conversion, state duplication)
- Defer what's uncertain (buffer pool, rendering unification)

Future developers should profile before optimizing and consolidate state through Rust StateMachine as planned.
