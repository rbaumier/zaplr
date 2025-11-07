# ADR 002: Unified Rendering System

## Status
Proposed

## Context

Currently using 3 different rendering systems:
- **Metal** for highlight rectangles (GPU)
- **CATextLayer** for labels (CPU)
- **CAShapeLayer** for arrows (CPU)

This creates:
- Complex synchronization between GPU and CPU
- Inconsistent performance characteristics
- Difficult maintenance

## Options

### Option A: All Metal
**Pros:**
- Consistent GPU rendering
- Best performance for many highlights
- No CPU/GPU sync issues

**Cons:**
- Text rendering in Metal is complex
- Need custom text rasterization
- More shader code to maintain

### Option B: All CALayer
**Pros:**
- Simpler code (no shaders)
- Built-in text rendering
- Easier to maintain

**Cons:**
- CPU-bound for many highlights
- Potential performance issues with > 50 highlights

### Option C: Hybrid (Current + Optimize)
**Pros:**
- Keep what works
- Optimize sync points
- Incremental improvement

**Cons:**
- Maintains complexity
- Sync issues remain

## Decision

**Choosing Option B: All CALayer** (with staged migration)

Rationale:
- Typical use: < 20 highlights (CALayer performs well)
- Simplification > marginal performance
- Easier to debug and maintain
- Can always add Metal optimization later if needed

## Implementation Plan

### Phase 1: Measure baseline
- Profile current system with Instruments
- Document performance with 10, 20, 50 highlights

### Phase 2: Prototype CALayer rectangles
- Replace Metal rectangles with CAShapeLayer
- Keep labels and arrows as-is
- Measure performance impact

### Phase 3: Optimize if needed
- If performance < 60fps with 20 highlights:
  - Add CALayer caching
  - Use layer.shouldRasterize
  - Implement view pooling

### Phase 4: Clean up
- Remove Metal code (shaders, pipeline, buffers)
- Simplify HighlightRenderer
- Reduce from 780 → ~400 lines

## Consequences

**Positive:**
- 50% code reduction
- Simpler architecture
- Easier to maintain
- No GPU/CPU sync issues

**Negative:**
- Potential performance regression for > 50 highlights
- Need to monitor performance carefully
- May need to add back Metal if users have many elements

## Metrics

Success criteria:
- ✅ 60fps with 20 highlights
- ✅ < 500ms to show all highlights
- ✅ Code reduction > 40%
- ✅ No visual regressions

## Next Steps

1. Profile current Metal implementation (baseline)
2. Create branch for CALayer prototype
3. Measure performance diff
4. Decide based on data

## References

- Current implementation: `Zaplr/Rendering/HighlightRenderer.swift`
- Differential rendering: Implemented in commit 5f66486
