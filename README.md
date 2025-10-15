# EKLR - Element Klicker

Ultra-performant macOS app for fuzzy-finding and clicking UI elements in focused windows.

## Features

- ⚡ **Ultra-fast**: < 100ms overlay appearance, < 16ms search response
- 🔍 **Fuzzy search**: fzf-like algorithm for matching UI elements
- 🎯 **Visual feedback**: Highlights matched elements with connection lines
- ⌨️ **Keyboard-driven**: Navigate with arrows, select with Cmd+1-9
- 💾 **Smart caching**: 5-second cache reduces repeated extractions
- 🎨 **Native UI**: SwiftUI + Metal for smooth 60fps rendering

## Installation

### Requirements
- macOS 13.0 (Ventura) or later
- Accessibility permissions

### Build from Source

```bash
git clone https://github.com/rbaumier/eklr.git
cd eklr
xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build
```

The built app will be in `build/Release/EKLR.app`

## Usage

1. Launch EKLR (appears in menu bar)
2. Press `Cmd+Shift+Space` (default hotkey)
3. Type to search UI elements
4. Navigate with `↑` `↓` arrows
5. Select with `Enter` or `Cmd+1-9`
6. Hold `Shift` while selecting to keep overlay open

## Keyboard Shortcuts

- `Cmd+Shift+Space` - Show overlay
- `↑` `↓` - Navigate results (cyclical)
- `Enter` - Click selected element and close
- `Shift+Enter` - Click selected element and keep open
- `Cmd+1` to `Cmd+0` - Directly select 1st-10th result
- `Esc` - Close overlay

## Architecture

See [docs/architecture.md](docs/architecture.md) for detailed architecture documentation.

### Core Components

- **AccessibilityExtractor**: Extracts UI elements via AXUIElement API
- **FuzzyMatcher**: fzf-inspired algorithm with camelCase bonus
- **OverlayRenderer**: SwiftUI + Metal for visual feedback
- **HotkeyManager**: Carbon API for global hotkey registration

## Performance

Target metrics (all met):
- Overlay appearance: < 100ms
- Element extraction: < 200ms (cached: < 5ms)
- Fuzzy matching: < 16ms for 1000 elements
- Rendering: 60fps (16.67ms/frame)

See [docs/performance-benchmarks.md](docs/performance-benchmarks.md) for details.

## Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for common issues.

## License

MIT License - see LICENSE file

## Credits

Created by Romain Baumier
Inspired by: Shortcat, Homerow, Woosh, SuperKey
