# Fix Accessibility Permissions, List Display, and Highlights Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Fix three critical issues: accessibility permissions being reset on each build, list scroll position not showing selected item, and Metal-based highlight renderer being disabled.

**Architecture:**
1. Code signing: Use stable developer identity instead of ad-hoc signing to preserve TCC permissions
2. List display: Fix ScrollView to automatically scroll to selected item (bottom) when overlay opens
3. Highlights: Fix Metal initialization by ensuring shaders are compiled, fallback to simple overlay rectangles if Metal unavailable

**Tech Stack:** Swift, SwiftUI, Metal/MetalKit, Xcode code signing, macOS Accessibility API

---

## Task 1: Fix Accessibility Permissions with Stable Code Signing

**Problem:** Ad-hoc code signing (`CODE_SIGN_IDENTITY = -`) creates a new signature on each build, causing macOS to treat it as a new app and reset TCC (Transparency, Consent, and Control) permissions.

**Files:**
- Modify: `EKLR.xcodeproj/project.pbxproj` (code signing settings)
- Verify: System Settings > Privacy & Security > Accessibility

**Step 1: Check current signing identity**

Run:
```bash
xcodebuild -showBuildSettings -scheme EKLR -configuration Debug 2>/dev/null | grep CODE_SIGN_IDENTITY
```

Expected output:
```
CODE_SIGN_IDENTITY = -
```

**Step 2: List available signing identities**

Run:
```bash
security find-identity -v -p codesigning
```

Expected: List of certificates including "Apple Development" or "Mac Developer"

**Step 3: Update Xcode project to use Apple Development identity**

Open Xcode:
1. Select EKLR project in navigator
2. Select EKLR target
3. Go to "Signing & Capabilities" tab
4. Check "Automatically manage signing"
5. Select your Team (or create one with your Apple ID)
6. Ensure "Signing Certificate" shows "Apple Development"

Alternative via command line (if you know your team ID):
```bash
# Find your team ID
security find-identity -v -p codesigning | grep "Apple Development"

# Update project (example, adjust for your team)
# This may require manual Xcode changes
```

**Step 4: Verify signing identity is stable**

Run:
```bash
xcodebuild -showBuildSettings -scheme EKLR -configuration Debug 2>/dev/null | grep CODE_SIGN_IDENTITY
```

Expected output (should NOT be "-"):
```
CODE_SIGN_IDENTITY = Apple Development
```

**Step 5: Clean build and verify permissions are preserved**

Run:
```bash
./build.sh
```

Expected:
- App builds successfully
- Accessibility permissions are preserved (no prompt to re-grant)

**Step 6: Test permissions persistence across builds**

1. Grant accessibility permission if needed
2. Run `./build.sh` again
3. Launch app with Cmd+Alt+Ctrl+Shift+F
4. Verify app works without permission prompt

**Step 7: Commit**

```bash
git add EKLR.xcodeproj/project.pbxproj
git commit -m "fix: use Apple Development signing to preserve accessibility permissions

- Changed from ad-hoc signing to Apple Development identity
- Prevents TCC permissions reset on each build
- Enables faster development iteration"
```

---

## Task 2: Fix List Scroll to Show Selected Item at Bottom

**Problem:** When overlay opens, ScrollView defaults to top position, hiding the selected item (best match) which is at the bottom of the reversed list.

**Files:**
- Modify: `EKLR/UI/SearchView.swift:54-58`
- Test: Open overlay and verify selected item is visible at bottom

**Step 1: Add onAppear to scroll to selected item**

In `SearchView.swift`, find the `ScrollViewReader` block (around line 27-59) and modify the ScrollView to include an `onAppear` modifier:

Current code (line 27-59):
```swift
ScrollViewReader { proxy in
    ScrollView {
        VStack(spacing: 4) {
            ForEach(Array(displayResults.enumerated()), id: \.element.id) { displayIndex, result in
                // ... ResultRow code ...
            }
        }
        .padding(padding)
    }
    .frame(height: listHeight)
    .background(...)
    .cornerRadius(8)
    .padding(.horizontal, 12)
    .padding(.bottom, 8)
    .onChange(of: selectedIndex) { newIndex in
        if !results.isEmpty && newIndex < results.count {
            proxy.scrollTo(results[newIndex].id, anchor: .center)
        }
    }
}
```

**Step 2: Add onAppear modifier**

Replace the `ScrollView` and its contents with:

```swift
ScrollViewReader { proxy in
    ScrollView {
        VStack(spacing: 4) {
            ForEach(Array(displayResults.enumerated()), id: \.element.id) { displayIndex, result in
                let originalIndex = limitedResults.count - 1 - displayIndex
                ResultRow(
                    result: result,
                    isSelected: originalIndex == selectedIndex,
                    index: originalIndex
                )
                .frame(height: rowHeight)
                .onTapGesture {
                    onSelect(result)
                }
                .id(result.id)
            }
        }
        .padding(padding)
    }
    .frame(height: listHeight)
    .background(
        VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
    )
    .cornerRadius(8)
    .padding(.horizontal, 12)
    .padding(.bottom, 8)
    .onAppear {
        // Scroll to selected item (bottom position) when overlay opens
        if !results.isEmpty && selectedIndex < results.count {
            proxy.scrollTo(results[selectedIndex].id, anchor: .bottom)
        }
    }
    .onChange(of: selectedIndex) { newIndex in
        if !results.isEmpty && newIndex < results.count {
            proxy.scrollTo(results[newIndex].id, anchor: .center)
        }
    }
}
```

**Step 3: Test scroll position**

Run:
```bash
./build.sh
```

Expected:
1. Open overlay with Cmd+Alt+Ctrl+Shift+F
2. Type a search query
3. Selected item (bottom, with blue background) should be visible at bottom of list
4. Pressing arrow up should scroll and show next item

**Step 4: Commit**

```bash
git add EKLR/UI/SearchView.swift
git commit -m "fix: scroll to selected item on overlay open

- Added onAppear to ScrollViewReader to scroll to selected item
- Uses .bottom anchor to show best match at bottom of list
- Improves UX by making selected item immediately visible"
```

---

## Task 3: Debug Metal Initialization and Add Fallback Renderer

**Problem:** HighlightRenderer shows "disabled" in logs, meaning Metal/shaders failed to initialize. Need to diagnose why and add a fallback using simple NSWindow overlays.

**Files:**
- Modify: `EKLR/Rendering/HighlightRenderer.swift` (add initialization logging and fallback)
- Verify: Check `/tmp/eklr-debug.log` for Metal initialization status

**Step 1: Add detailed Metal initialization logging**

In `HighlightRenderer.swift`, modify the `init()` method to add detailed logging:

Current code (lines 26-76):
```swift
override init() {
    // Try to initialize Metal - but don't crash if it fails
    var tempDevice: MTLDevice? = nil
    // ... existing code ...
```

Replace with:
```swift
override init() {
    print("🔧 HighlightRenderer.init() starting...")
    logToFile("🔧 HighlightRenderer.init() starting...")

    // Try to initialize Metal - but don't crash if it fails
    var tempDevice: MTLDevice? = nil
    var tempCommandQueue: MTLCommandQueue? = nil
    var tempPipelineState: MTLRenderPipelineState? = nil

    // Step 1: Check if Metal device is available
    guard let device = MTLCreateSystemDefaultDevice() else {
        print("❌ Metal device not available")
        logToFile("❌ Metal device not available")
        self.device = nil
        self.commandQueue = nil
        self.pipelineState = nil
        super.init()
        return
    }
    print("✅ Metal device created: \(device.name)")
    logToFile("✅ Metal device: \(device.name)")
    tempDevice = device

    // Step 2: Create command queue
    guard let commandQueue = device.makeCommandQueue() else {
        print("❌ Failed to create Metal command queue")
        logToFile("❌ Failed to create command queue")
        self.device = nil
        self.commandQueue = nil
        self.pipelineState = nil
        super.init()
        return
    }
    print("✅ Command queue created")
    logToFile("✅ Command queue created")
    tempCommandQueue = commandQueue

    // Step 3: Load shader library
    guard let library = device.makeDefaultLibrary() else {
        print("❌ Failed to load default Metal library (shaders not compiled)")
        logToFile("❌ Default library not found - shaders missing")
        self.device = tempDevice
        self.commandQueue = tempCommandQueue
        self.pipelineState = nil
        super.init()
        return
    }
    print("✅ Default library loaded")
    logToFile("✅ Default library loaded")

    // Step 4: Load vertex function
    guard let vertexFunction = library.makeFunction(name: "vertex_main") else {
        print("❌ Failed to load vertex_main function")
        logToFile("❌ vertex_main function not found")
        self.device = tempDevice
        self.commandQueue = tempCommandQueue
        self.pipelineState = nil
        super.init()
        return
    }
    print("✅ vertex_main loaded")
    logToFile("✅ vertex_main loaded")

    // Step 5: Load fragment function
    guard let fragmentFunction = library.makeFunction(name: "fragment_main") else {
        print("❌ Failed to load fragment_main function")
        logToFile("❌ fragment_main function not found")
        self.device = tempDevice
        self.commandQueue = tempCommandQueue
        self.pipelineState = nil
        super.init()
        return
    }
    print("✅ fragment_main loaded")
    logToFile("✅ fragment_main loaded")

    // Step 6: Create pipeline
    let pipelineDescriptor = MTLRenderPipelineDescriptor()
    pipelineDescriptor.vertexFunction = vertexFunction
    pipelineDescriptor.fragmentFunction = fragmentFunction
    pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

    // Enable blending for transparency
    pipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
    pipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
    pipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
    pipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
    pipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
    pipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
    pipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

    do {
        tempPipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        self.isEnabled = true
        print("✅ Metal renderer initialized successfully")
        logToFile("✅ Metal renderer fully initialized")
    } catch {
        print("⚠️ Failed to create Metal pipeline state: \(error)")
        logToFile("⚠️ Pipeline creation failed: \(error.localizedDescription)")
    }

    self.device = tempDevice
    self.commandQueue = tempCommandQueue
    self.pipelineState = tempPipelineState

    super.init()

    if isEnabled, let device = device {
        setupWindow(device: device)
    } else {
        print("⚠️ Metal renderer disabled, highlights will not work")
        logToFile("⚠️ Renderer disabled - no highlights available")
    }
}
```

**Step 2: Rebuild and check logs**

Run:
```bash
./build.sh
```

Then trigger overlay and check logs:
```bash
tail -50 /tmp/eklr-debug.log | grep -E "(🔧|Metal|✅|❌)"
```

Expected output should show exactly where Metal initialization fails.

**Step 3: Verify shaders are in build**

Check if Metal shaders are being compiled:

```bash
ls -la build/Build/Products/Debug/EKLR.app/Contents/Resources/*.metallib
```

Expected: Should see `default.metallib` file

If missing, check Xcode build settings:
1. Open Xcode
2. Select EKLR target
3. Build Phases
4. Check "Compile Metal" phase exists and includes shader files

**Step 4: Commit diagnostic changes**

```bash
git add EKLR/Rendering/HighlightRenderer.swift
git commit -m "debug: add detailed Metal initialization logging

- Added step-by-step logging for Metal initialization
- Logs device, queue, library, functions, and pipeline creation
- Writes to /tmp/eklr-debug.log for easier debugging"
```

---

## Task 4: Implement Simple Fallback Highlight Renderer

**Problem:** Metal may not be available in all environments. Need a simple fallback that uses NSWindow overlays with colored borders.

**Files:**
- Create: `EKLR/Rendering/SimpleHighlightRenderer.swift`
- Modify: `EKLR/UI/OverlayWindow.swift` (use SimpleHighlightRenderer as fallback)

**Step 1: Create SimpleHighlightRenderer**

Create new file `EKLR/Rendering/SimpleHighlightRenderer.swift`:

```swift
import AppKit

/// Simple highlight renderer using NSWindow overlays (fallback when Metal unavailable)
class SimpleHighlightRenderer {
    private var highlightWindows: [NSWindow] = []

    struct Highlight {
        let frame: CGRect
        let color: NSColor
        let lineWidth: CGFloat
        let label: String?  // Optional keyboard shortcut label
    }

    func show(highlights: [Highlight]) {
        // Remove old windows
        hide()

        print("🎨 SimpleHighlightRenderer showing \(highlights.count) highlights")

        for highlight in highlights {
            // Create window for border
            let window = createHighlightWindow(for: highlight)
            highlightWindows.append(window)
            window.orderFront(nil)

            // Create label window if needed
            if let label = highlight.label {
                let labelWindow = createLabelWindow(for: highlight, label: label)
                highlightWindows.append(labelWindow)
                labelWindow.orderFront(nil)
            }
        }
    }

    func hide() {
        for window in highlightWindows {
            window.orderOut(nil)
            window.close()
        }
        highlightWindows.removeAll()
    }

    private func createHighlightWindow(for highlight: Highlight) -> NSWindow {
        let window = NSWindow(
            contentRect: highlight.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 1)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Create border view
        let borderView = BorderView(frame: NSRect(origin: .zero, size: highlight.frame.size))
        borderView.borderColor = highlight.color
        borderView.borderWidth = highlight.lineWidth
        window.contentView = borderView

        return window
    }

    private func createLabelWindow(for highlight: Highlight, label: String) -> NSWindow {
        // Position label in top-right corner of highlight
        let labelSize = CGSize(width: 60, height: 24)
        let labelOrigin = CGPoint(
            x: highlight.frame.maxX - labelSize.width - 4,
            y: highlight.frame.maxY - labelSize.height - 4
        )
        let labelFrame = CGRect(origin: labelOrigin, size: labelSize)

        let window = NSWindow(
            contentRect: labelFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 2)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Create label view
        let labelView = NSTextField(frame: NSRect(origin: .zero, size: labelSize))
        labelView.stringValue = label
        labelView.alignment = .center
        labelView.textColor = .white
        labelView.backgroundColor = NSColor.black.withAlphaComponent(0.8)
        labelView.font = .systemFont(ofSize: 12, weight: .bold)
        labelView.isBordered = false
        labelView.isEditable = false
        labelView.isSelectable = false
        labelView.wantsLayer = true
        labelView.layer?.cornerRadius = 4

        window.contentView = labelView

        return window
    }
}

/// Custom view for drawing border
class BorderView: NSView {
    var borderColor: NSColor = .yellow
    var borderWidth: CGFloat = 3.0

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let context = NSGraphicsContext.current?.cgContext else { return }

        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(borderWidth)
        context.stroke(bounds.insetBy(dx: borderWidth / 2, dy: borderWidth / 2))
    }
}
```

**Step 2: Add SimpleHighlightRenderer to Xcode project**

1. Open Xcode
2. Right-click on `EKLR/Rendering` folder
3. New File > Swift File
4. Name: `SimpleHighlightRenderer.swift`
5. Paste the code from Step 1

**Step 3: Modify OverlayWindow to use SimpleHighlightRenderer as fallback**

In `EKLR/UI/OverlayWindow.swift`, add a simple renderer property and modify the initialization:

After line 45 (after `private let extractor...`), add:
```swift
private var simpleHighlightRenderer: SimpleHighlightRenderer?
```

In the `init()` method, after initializing `highlightRenderer`, add:
```swift
// Create simple fallback renderer if Metal unavailable
if !highlightRenderer.isEnabled {
    print("🔄 Metal unavailable, using SimpleHighlightRenderer as fallback")
    simpleHighlightRenderer = SimpleHighlightRenderer()
}
```

**Step 4: Update updateHighlights() to use fallback**

In `updateHighlights()` method (around line 245-285), modify to use simple renderer when Metal is unavailable:

Replace the final show/hide block:
```swift
print("  Total highlights: \(highlights.count)")
if highlights.isEmpty {
    print("  -> Hiding highlights (empty)")
    highlightRenderer.hide()
} else {
    print("  -> Showing \(highlights.count) highlights")
    highlightRenderer.show(highlights: highlights)
}
```

With:
```swift
print("  Total highlights: \(highlights.count)")
if highlights.isEmpty {
    print("  -> Hiding highlights (empty)")
    if highlightRenderer.isEnabled {
        highlightRenderer.hide()
    } else {
        simpleHighlightRenderer?.hide()
    }
} else {
    print("  -> Showing \(highlights.count) highlights")
    if highlightRenderer.isEnabled {
        highlightRenderer.show(highlights: highlights)
    } else {
        // Convert to SimpleHighlightRenderer format
        let simpleHighlights = highlights.enumerated().map { index, h in
            let label = index < 9 ? "⌘\(index + 1)" : nil
            return SimpleHighlightRenderer.Highlight(
                frame: h.frame,
                color: h.color,
                lineWidth: h.lineWidth,
                label: label
            )
        }
        simpleHighlightRenderer?.show(highlights: simpleHighlights)
    }
}
```

**Step 5: Test fallback renderer**

Run:
```bash
./build.sh
```

Then:
1. Open overlay with Cmd+Alt+Ctrl+Shift+F
2. Type search query
3. Should see yellow borders around matches (even if Metal failed)
4. Selected match should have thicker border
5. First 9 matches should show keyboard shortcut labels

**Step 6: Commit**

```bash
git add EKLR/Rendering/SimpleHighlightRenderer.swift EKLR/UI/OverlayWindow.swift
git commit -m "feat: add SimpleHighlightRenderer fallback for when Metal unavailable

- Created NSWindow-based highlight renderer as Metal fallback
- Shows colored borders and keyboard shortcut labels
- Automatically used when Metal initialization fails
- Ensures highlights work on all systems"
```

---

## Task 5: Add Keyboard Shortcut Labels to Metal Renderer

**Problem:** Metal renderer works but doesn't show keyboard shortcut labels (⌘1, ⌘2, etc.) next to highlights.

**Files:**
- Modify: `EKLR/Rendering/HighlightRenderer.swift`
- Modify: `EKLR/UI/OverlayWindow.swift`

**Step 1: Add label support to Metal Highlight struct**

In `HighlightRenderer.swift`, modify the `Highlight` struct (around line 18):

```swift
struct Highlight {
    let frame: CGRect
    let color: NSColor
    let lineWidth: CGFloat
    let connectionStart: CGPoint
    let connectionEnd: CGPoint
    let label: String?  // NEW: keyboard shortcut label
}
```

**Step 2: Add label windows array**

After `private var highlightWindow: NSWindow?` (line 11), add:
```swift
private var labelWindows: [NSWindow] = []
```

**Step 3: Update show() to create label windows**

In the `show()` method, after `highlightWindow?.orderFront(nil)`, add:

```swift
// Clean up old label windows
for window in labelWindows {
    window.orderOut(nil)
    window.close()
}
labelWindows.removeAll()

// Create label windows for highlights with labels
for highlight in highlights where highlight.label != nil {
    let labelWindow = createLabelWindow(for: highlight)
    labelWindows.append(labelWindow)
    labelWindow.orderFront(nil)
}
```

**Step 4: Add createLabelWindow method**

Add this method after the `show()` method:

```swift
private func createLabelWindow(for highlight: Highlight) -> NSWindow {
    guard let label = highlight.label else {
        fatalError("createLabelWindow called without label")
    }

    // Position label in top-right corner of highlight
    let labelSize = CGSize(width: 60, height: 24)
    let labelOrigin = CGPoint(
        x: highlight.frame.maxX - labelSize.width - 4,
        y: highlight.frame.maxY - labelSize.height - 4
    )
    let labelFrame = CGRect(origin: labelOrigin, size: labelSize)

    let window = NSWindow(
        contentRect: labelFrame,
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )

    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 2)
    window.ignoresMouseEvents = true
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

    // Create label view
    let labelView = NSTextField(frame: NSRect(origin: .zero, size: labelSize))
    labelView.stringValue = label
    labelView.alignment = .center
    labelView.textColor = .white
    labelView.backgroundColor = NSColor.black.withAlphaComponent(0.8)
    labelView.font = .systemFont(ofSize: 12, weight: .bold)
    labelView.isBordered = false
    labelView.isEditable = false
    labelView.isSelectable = false
    labelView.wantsLayer = true
    labelView.layer?.cornerRadius = 4

    window.contentView = labelView

    return window
}
```

**Step 5: Update hide() to clean up label windows**

In the `hide()` method, after `highlightWindow?.orderOut(nil)`, add:

```swift
// Clean up label windows
for window in labelWindows {
    window.orderOut(nil)
    window.close()
}
labelWindows.removeAll()
```

**Step 6: Update OverlayWindow to pass labels**

In `EKLR/UI/OverlayWindow.swift`, modify `updateHighlights()` to add labels:

Find the line where highlights are appended (around line 268):
```swift
highlights.append(HighlightRenderer.Highlight(
    frame: result.element.frame,
    color: color,
    lineWidth: lineWidth,
    connectionStart: overlayBottomCenter,
    connectionEnd: elementCenter
))
```

Replace with:
```swift
// Generate keyboard shortcut label
let label: String?
if index < 9 {
    label = "⌘\(index + 1)"
} else if index < 35 {
    let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
                   "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    let letterIndex = index - 9
    label = letterIndex < letters.count ? "⌘\(letters[letterIndex])" : nil
} else {
    label = nil
}

highlights.append(HighlightRenderer.Highlight(
    frame: result.element.frame,
    color: color,
    lineWidth: lineWidth,
    connectionStart: overlayBottomCenter,
    connectionEnd: elementCenter,
    label: label
))
```

**Step 7: Test keyboard shortcut labels**

Run:
```bash
./build.sh
```

Then:
1. Open overlay
2. Type search query
3. Should see ⌘1, ⌘2, etc. labels in top-right corner of each highlight
4. Labels should have black semi-transparent background
5. Only first 9 items get number labels, then ⌘A-⌘Z for next 26

**Step 8: Commit**

```bash
git add EKLR/Rendering/HighlightRenderer.swift EKLR/UI/OverlayWindow.swift
git commit -m "feat: add keyboard shortcut labels to highlights

- Added label support to Metal-based highlights
- Shows ⌘1-⌘9 and ⌘A-⌘Z labels on highlights
- Labels positioned in top-right corner with dark background
- Makes keyboard shortcuts discoverable"
```

---

## Verification Checklist

After completing all tasks, verify:

- [ ] Build app without needing to re-grant accessibility permissions
- [ ] Open overlay and selected item (bottom) is visible immediately
- [ ] Highlights appear as yellow borders around matches
- [ ] Selected match has thicker/brighter border
- [ ] Keyboard shortcut labels (⌘1, ⌘2, etc.) visible on highlights
- [ ] Arrow keys navigate correctly (down = visual down, up = visual up)
- [ ] Pressing Cmd+1 through Cmd+9 selects respective match
- [ ] Check `/tmp/eklr-debug.log` shows Metal initialization success or clear failure reason

---

## Notes

**DRY:** Both Metal and Simple renderers share Highlight structure concept.

**YAGNI:** Metal renderer is nice-to-have but Simple fallback ensures functionality.

**TDD:** Manual testing required since UI rendering is visual. Each task includes specific test steps.

**Frequent commits:** Each task ends with a commit. Keep commits focused and atomic.
