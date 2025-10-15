# Performance Benchmarks

## Target Metrics
- Overlay appearance: < 100ms from hotkey press
- Element extraction: < 200ms (with cache: < 5ms)
- Fuzzy matching: < 16ms for 1000 elements
- Highlight rendering: 60fps (16ms/frame)

## Benchmark Results

### Test Date: [To be filled during testing]

**System:**
- macOS: [version]
- CPU: [model]
- RAM: [amount]

**Results:**
- Overlay appearance: [X]ms
- Element extraction (cold): [X]ms
- Element extraction (cached): [X]ms
- Fuzzy match (100 elements): [X]ms
- Fuzzy match (1000 elements): [X]ms
- Highlight render frame time: [X]ms

## Profiling Commands

```bash
# Profile with Instruments
xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build
instruments -t "Time Profiler" build/Release/EKLR.app

# Memory profiling
instruments -t "Leaks" build/Release/EKLR.app
```

## Known Bottlenecks
- [ ] Initial element extraction on complex windows
- [ ] Metal vertex buffer creation per frame
- [ ] String comparison in fuzzy matcher

## Optimization TODO
- [ ] Pre-allocate Metal buffers
- [ ] Use SIMD for character comparison
- [ ] Background thread for element extraction
