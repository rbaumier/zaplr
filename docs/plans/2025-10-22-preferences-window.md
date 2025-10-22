# Preferences Window Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Build a unified preferences window with sidebar navigation for license management and customizable keyboard shortcuts.

**Architecture:** NavigationSplitView-based preferences window with two sections (License, Shortcuts). Custom hotkey recorder component for capturing key combinations. Integration with existing LicenseManager and HotkeyManager systems. Silent validation (no error messages, just wait for valid input).

**Tech Stack:** SwiftUI (NavigationSplitView, @AppStorage), Carbon Events API (hotkey recording), existing LicenseManager/HotkeyManager

---

## Task 1: Create Preference Section Enum and Sidebar

**Files:**
- Create: `ZAPLR/UI/PreferencesSidebar.swift`

**Step 1: Create PreferenceSection enum**

```swift
import SwiftUI

enum PreferenceSection: String, CaseIterable, Identifiable {
    case license = "License"
    case shortcuts = "Shortcuts"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .license: return "key.fill"
        case .shortcuts: return "keyboard.fill"
        }
    }
}
```

**Step 2: Create PreferencesSidebar view**

```swift
struct PreferencesSidebar: View {
    @Binding var selection: PreferenceSection

    var body: some View {
        List(PreferenceSection.allCases, selection: $selection) { section in
            Label(section.rawValue, systemImage: section.icon)
                .tag(section)
        }
        .listStyle(.sidebar)
        .frame(minWidth: 180)
    }
}
```

**Step 3: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add ZAPLR/UI/PreferencesSidebar.swift
git commit -m "feat: add preferences sidebar with section enum"
```

---

## Task 2: Create HotkeyRecorder Component

**Files:**
- Create: `ZAPLR/UI/HotkeyRecorderView.swift`

**Step 1: Create HotkeyRecorderView structure**

```swift
import SwiftUI
import Carbon

struct HotkeyRecorderView: View {
    let label: String
    @Binding var keyCode: UInt32
    @Binding var modifiers: UInt32

    @State private var isRecording = false
    @State private var eventMonitor: Any?

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 120, alignment: .leading)

            Text(displayString)
                .font(.system(.body, design: .monospaced))
                .frame(minWidth: 150, alignment: .leading)
                .padding(8)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(4)

            Button(isRecording ? "Recording..." : "Record") {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            }
            .disabled(isRecording)
        }
    }

    private var displayString: String {
        if isRecording {
            return "Press keys..."
        }
        return formatHotkey(keyCode: keyCode, modifiers: modifiers)
    }

    private func formatHotkey(keyCode: UInt32, modifiers: UInt32) -> String {
        var result = ""

        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }

        // Convert keyCode to character (simplified - expand as needed)
        let keyChar: String
        switch keyCode {
        case 0: keyChar = "A"
        case 1: keyChar = "S"
        case 2: keyChar = "D"
        case 3: keyChar = "F"
        case 15: keyChar = "R"
        default: keyChar = "?"
        }

        result += " \(keyChar)"
        return result
    }

    private func startRecording() {
        isRecording = true

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let newKeyCode = UInt32(event.keyCode)
            let newModifiers = event.modifierFlags.carbonModifiers

            // Validation: must have at least one modifier
            guard newModifiers != 0 else {
                return nil // Silent rejection, stay recording
            }

            // Try to register temporarily to verify it works
            // For now, just accept any key with modifiers
            keyCode = newKeyCode
            modifiers = newModifiers

            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        if contains(.control) { result |= UInt32(controlKey) }
        if contains(.option) { result |= UInt32(optionKey) }
        if contains(.shift) { result |= UInt32(shiftKey) }
        if contains(.command) { result |= UInt32(cmdKey) }
        return result
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add ZAPLR/UI/HotkeyRecorderView.swift
git commit -m "feat: add hotkey recorder component with silent validation"
```

---

## Task 3: Create ShortcutsPreferencesView

**Files:**
- Create: `ZAPLR/UI/ShortcutsPreferencesView.swift`

**Step 1: Create ShortcutsPreferencesView**

```swift
import SwiftUI

struct ShortcutsPreferencesView: View {
    @AppStorage("triggerHotkeyKeyCode") private var triggerKeyCode: UInt32 = 3 // F
    @AppStorage("triggerHotkeyModifiers") private var triggerModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)
    @AppStorage("refreshHotkeyKeyCode") private var refreshKeyCode: UInt32 = 15 // R
    @AppStorage("refreshHotkeyModifiers") private var refreshModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    var onShortcutChanged: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Keyboard Shortcuts")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                HotkeyRecorderView(
                    label: "Trigger Overlay:",
                    keyCode: $triggerKeyCode,
                    modifiers: $triggerModifiers
                )
                .onChange(of: triggerKeyCode) { _ in onShortcutChanged() }
                .onChange(of: triggerModifiers) { _ in onShortcutChanged() }

                HotkeyRecorderView(
                    label: "Refresh Scan:",
                    keyCode: $refreshKeyCode,
                    modifiers: $refreshModifiers
                )
                .onChange(of: refreshKeyCode) { _ in onShortcutChanged() }
                .onChange(of: refreshModifiers) { _ in onShortcutChanged() }
            }
            .padding()
            .background(Color.gray.opacity(0.05))
            .cornerRadius(8)

            Text("Click Record to set a new shortcut. Press any key combination with modifier keys.")
                .font(.caption)
                .foregroundColor(.secondary)

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add ZAPLR/UI/ShortcutsPreferencesView.swift
git commit -m "feat: add shortcuts preferences view with hotkey recorders"
```

---

## Task 4: Create LicensePreferencesView

**Files:**
- Create: `ZAPLR/UI/LicensePreferencesView.swift`
- Reference: `ZAPLR/UI/LicenseWindow.swift` (existing logic to adapt)

**Step 1: Create LicensePreferencesView with status display**

```swift
import SwiftUI

struct LicensePreferencesView: View {
    @State private var licenseKey: String = ""
    @State private var statusMessage: String = ""
    @State private var isValidating: Bool = false
    @State private var showSuccess: Bool = false
    @State private var showLicenseInput: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("License")
                .font(.title2)
                .fontWeight(.semibold)

            // Current License Status
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Status:")
                        .fontWeight(.medium)

                    if LicenseManager.shared.isLicensed {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Licensed")
                                .foregroundColor(.green)
                        }
                    } else if LicenseManager.shared.daysRemaining > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("Trial (\(LicenseManager.shared.daysRemaining) days remaining)")
                                .foregroundColor(.orange)
                        }
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.red)
                            Text("Trial Expired")
                                .foregroundColor(.red)
                        }
                    }
                }

                if LicenseManager.shared.isLicensed, let key = LicenseManager.shared.getLicenseKey() {
                    HStack {
                        Text("Key:")
                            .fontWeight(.medium)
                        Text(maskLicenseKey(key))
                            .font(.system(.body, design: .monospaced))
                    }
                }
            }
            .padding()
            .background(Color.gray.opacity(0.05))
            .cornerRadius(8)

            // License Input Section
            if !LicenseManager.shared.isLicensed || showLicenseInput {
                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text(LicenseManager.shared.isLicensed ? "Change License" : "Enter License Key")
                        .font(.headline)

                    TextField("ZAPLR_xxxx-xxxx-xxxx-xxxx", text: $licenseKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .disabled(isValidating)

                    if !statusMessage.isEmpty {
                        Text(statusMessage)
                            .foregroundColor(showSuccess ? .green : .red)
                            .font(.caption)
                    }

                    HStack(spacing: 12) {
                        Button(action: validateLicense) {
                            if isValidating {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .frame(width: 80)
                            } else {
                                Text("Activate")
                                    .frame(width: 80)
                            }
                        }
                        .disabled(licenseKey.isEmpty || isValidating)

                        Button("Buy License") {
                            if let url = URL(string: PolarConfig.checkoutURL) {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .buttonStyle(.link)
                    }
                }
            } else {
                Divider()

                HStack(spacing: 12) {
                    Button("Change License") {
                        showLicenseInput = true
                        licenseKey = ""
                        statusMessage = ""
                    }

                    Button("Deactivate License") {
                        LicenseManager.shared.clearLicense()
                        showLicenseInput = false
                    }
                }
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func maskLicenseKey(_ key: String) -> String {
        let parts = key.split(separator: "-")
        guard parts.count == 4 else { return key }
        return "\(parts[0])-****-****-\(parts[3])"
    }

    private func validateLicense() {
        let trimmedKey = licenseKey.trimmingCharacters(in: .whitespaces)

        guard LicenseManager.shared.validateLicenseKeyFormat(trimmedKey) else {
            statusMessage = "Invalid license key format"
            showSuccess = false
            return
        }

        isValidating = true
        statusMessage = "Validating..."
        showSuccess = false

        Task {
            let status = await LicenseManager.shared.validateLicenseWithPolar(trimmedKey)

            await MainActor.run {
                isValidating = false

                switch status {
                case .valid, .validOffline:
                    LicenseManager.shared.saveLicenseKey(trimmedKey)
                    statusMessage = "License activated successfully!"
                    showSuccess = true

                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        showLicenseInput = false
                        statusMessage = ""
                    }

                case .invalid(let message):
                    statusMessage = message
                    showSuccess = false

                default:
                    statusMessage = "Validation failed"
                    showSuccess = false
                }
            }
        }
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add ZAPLR/UI/LicensePreferencesView.swift
git commit -m "feat: add license preferences view with status display"
```

---

## Task 5: Create PreferencesWindow Container

**Files:**
- Create: `ZAPLR/UI/PreferencesWindow.swift`

**Step 1: Create PreferencesWindow with NavigationSplitView**

```swift
import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .license
    @Environment(\.dismiss) private var dismiss

    var onShortcutChanged: () -> Void

    var body: some View {
        NavigationSplitView {
            PreferencesSidebar(selection: $selectedSection)
        } detail: {
            Group {
                switch selectedSection {
                case .license:
                    LicensePreferencesView()
                case .shortcuts:
                    ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                }
            }
        }
        .frame(minWidth: 600, minHeight: 400)
        .navigationTitle("Preferences")
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add ZAPLR/UI/PreferencesWindow.swift
git commit -m "feat: add preferences window with navigation split view"
```

---

## Task 6: Update HotkeyManager for Dynamic Hotkeys

**Files:**
- Modify: `ZAPLR/Core/HotkeyManager.swift`

**Step 1: Add support for multiple hotkeys and dynamic registration**

Add to `HotkeyManager` class:

```swift
// Add to existing class properties
private var refreshHotKeyRef: EventHotKeyRef?
private let refreshHotkeyID = EventHotKeyID(signature: OSType(0x48544B52), id: 2) // 'HTKR'
var onRefreshPressed: (() -> Void)?

// Add new method for updating trigger hotkey
func updateTriggerHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
    unregisterTriggerHotkey()
    return registerHotkey(keyCode: keyCode, modifiers: modifiers)
}

// Add new method for registering refresh hotkey
func registerRefreshHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
    var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

    let handler: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
        guard let userData = userData else { return OSStatus(eventNotHandledErr) }
        let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()

        var hotkeyID = EventHotKeyID()
        GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                         nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)

        if hotkeyID.id == 2 { // Refresh hotkey
            DispatchQueue.main.async {
                manager.onRefreshPressed?()
            }
        }

        return noErr
    }

    let selfPointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

    let installStatus = InstallEventHandler(
        GetApplicationEventTarget(),
        handler,
        1,
        &eventType,
        selfPointer,
        &eventHandler
    )

    guard installStatus == noErr else {
        print("Failed to install refresh event handler: \(installStatus)")
        return false
    }

    let registerStatus = RegisterEventHotKey(
        keyCode,
        modifiers,
        refreshHotkeyID,
        GetApplicationEventTarget(),
        0,
        &refreshHotKeyRef
    )

    guard registerStatus == noErr else {
        print("Failed to register refresh hotkey: \(registerStatus)")
        return false
    }

    return true
}

// Add new method for updating refresh hotkey
func updateRefreshHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
    unregisterRefreshHotkey()
    return registerRefreshHotkey(keyCode: keyCode, modifiers: modifiers)
}

// Add separate unregister methods
private func unregisterTriggerHotkey() {
    if let hotKeyRef = hotKeyRef {
        UnregisterEventHotKey(hotKeyRef)
        self.hotKeyRef = nil
    }
}

private func unregisterRefreshHotkey() {
    if let refreshHotKeyRef = refreshHotKeyRef {
        UnregisterEventHotKey(refreshHotKeyRef)
        self.refreshHotKeyRef = nil
    }
}

// Update existing unregisterHotkey to unregister both
func unregisterHotkey() {
    unregisterTriggerHotkey()
    unregisterRefreshHotkey()

    if let eventHandler = eventHandler {
        RemoveEventHandler(eventHandler)
        self.eventHandler = nil
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add ZAPLR/Core/HotkeyManager.swift
git commit -m "feat: add dynamic hotkey registration and refresh hotkey support"
```

---

## Task 7: Add MenuBarManager Preferences Menu Item

**Files:**
- Modify: `ZAPLR/Core/MenuBarManager.swift`

**Step 1: Add preferences menu item**

Find the menu construction code and add preferences item after "About":

```swift
// Add after "About ZAPLR" menu item
menu.addItem(NSMenuItem.separator())

let preferencesItem = NSMenuItem(
    title: "Preferences...",
    action: #selector(AppDelegate.openPreferences),
    keyEquivalent: ","
)
menu.addItem(preferencesItem)

menu.addItem(NSMenuItem.separator())
```

**Step 2: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add ZAPLR/Core/MenuBarManager.swift
git commit -m "feat: add preferences menu item to menu bar"
```

---

## Task 8: Integrate PreferencesWindow in ZAPLRApp

**Files:**
- Modify: `ZAPLR/ZAPLRApp.swift`

**Step 1: Add preferences window state and handler**

Add to `ZAPLRApp` or `AppDelegate`:

```swift
// Add property
@State private var preferencesWindow: NSWindow?

// Add method
@objc func openPreferences() {
    if let window = preferencesWindow, window.isVisible {
        window.makeKeyAndOrderFront(nil)
        return
    }

    let contentView = PreferencesWindow(onShortcutChanged: {
        self.reloadHotkeys()
    })

    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 700, height: 500),
        styleMask: [.titled, .closable, .resizable],
        backing: .buffered,
        defer: false
    )
    window.center()
    window.title = "Preferences"
    window.contentView = NSHostingView(rootView: contentView)
    window.makeKeyAndOrderFront(nil)
    window.setFrameAutosaveName("PreferencesWindow")

    preferencesWindow = window
}

// Add method to reload hotkeys
private func reloadHotkeys() {
    @AppStorage("triggerHotkeyKeyCode") var triggerKeyCode: UInt32 = 3
    @AppStorage("triggerHotkeyModifiers") var triggerModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)
    @AppStorage("refreshHotkeyKeyCode") var refreshKeyCode: UInt32 = 15
    @AppStorage("refreshHotkeyModifiers") var refreshModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    _ = hotkeyManager.updateTriggerHotkey(keyCode: triggerKeyCode, modifiers: triggerModifiers)
    _ = hotkeyManager.updateRefreshHotkey(keyCode: refreshKeyCode, modifiers: refreshModifiers)
}
```

**Step 2: Add refresh scan handler**

```swift
// In app initialization, after setting up trigger hotkey
hotkeyManager.onRefreshPressed = {
    // Re-scan accessibility tree for current app
    if let currentApp = NSWorkspace.shared.frontmostApplication {
        // Trigger accessibility re-extraction
        // This should call the same logic as when overlay is shown
        // but without showing the overlay
        self.refreshAccessibilityScan(for: currentApp)
    }
}

private func refreshAccessibilityScan(for app: NSRunningApplication) {
    // Clear cached UI elements and rebuild spatial navigation
    // Implementation depends on how AccessibilityExtractor is structured
    // This is a placeholder - adapt to actual implementation
}
```

**Step 3: Add Cmd+, keyboard shortcut in app body**

```swift
// In the WindowGroup or main view
.commands {
    CommandGroup(replacing: .appSettings) {
        Button("Preferences...") {
            openPreferences()
        }
        .keyboardShortcut(",", modifiers: .command)
    }
}
```

**Step 4: Load saved hotkeys on app startup**

```swift
// In app initialization
func setupHotkeys() {
    @AppStorage("triggerHotkeyKeyCode") var triggerKeyCode: UInt32 = 3
    @AppStorage("triggerHotkeyModifiers") var triggerModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)
    @AppStorage("refreshHotkeyKeyCode") var refreshKeyCode: UInt32 = 15
    @AppStorage("refreshHotkeyModifiers") var refreshModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    _ = hotkeyManager.registerHotkey(keyCode: triggerKeyCode, modifiers: triggerModifiers)
    _ = hotkeyManager.registerRefreshHotkey(keyCode: refreshKeyCode, modifiers: refreshModifiers)
}
```

**Step 5: Build and verify**

Run: `xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR build`
Expected: Build succeeds

**Step 6: Commit**

```bash
git add ZAPLR/ZAPLRApp.swift
git commit -m "feat: integrate preferences window with app lifecycle and hotkey management"
```

---

## Task 9: Manual Testing

**Files:**
- All created/modified files

**Step 1: Test preferences window opening**

1. Build and run app
2. Click menu bar icon → "Preferences..."
3. Verify window opens centered with sidebar
4. Press Cmd+,
5. Verify window opens or comes to front

Expected: Preferences window opens correctly

**Step 2: Test sidebar navigation**

1. Click "License" in sidebar
2. Verify license view shows on right
3. Click "Shortcuts" in sidebar
4. Verify shortcuts view shows on right
5. Close window and reopen
6. Verify last selected section is remembered

Expected: Sidebar navigation works, selection persists

**Step 3: Test license functionality**

1. Open preferences → License section
2. Verify current license status displays correctly
3. If trial: verify days remaining shown
4. If licensed: verify masked key shown
5. Test license activation flow
6. Test "Deactivate License" button

Expected: All license features work as in original LicenseWindow

**Step 4: Test hotkey recording**

1. Open preferences → Shortcuts section
2. Click "Record" for Trigger Overlay
3. Press Cmd+Shift+Option+Control+T
4. Verify shortcut updates to "⌃⌥⇧⌘ T"
5. Click "Record" for Refresh Scan
6. Press just "R" (no modifiers)
7. Verify stays in recording mode (silent rejection)
8. Press Cmd+R
9. Verify shortcut updates to "⌘ R"

Expected: Recording works, silent validation, display updates

**Step 5: Test hotkey functionality**

1. Set custom trigger hotkey (e.g., Cmd+Shift+T)
2. Close preferences
3. Make another app frontmost
4. Press custom hotkey
5. Verify ZAPLR overlay appears
6. Set custom refresh hotkey (e.g., Cmd+R)
7. Press refresh hotkey
8. Verify accessibility tree is re-scanned (no visible change, but no errors)

Expected: Custom hotkeys work immediately

**Step 6: Test window behavior**

1. Resize preferences window
2. Move window to different position
3. Close and reopen
4. Verify size/position remembered
5. Test Cmd+W closes window
6. Test ESC closes window
7. Test red close button

Expected: Window state persists, all close methods work

**Step 7: Test app restart persistence**

1. Set custom hotkeys
2. Quit app completely
3. Restart app
4. Press custom hotkeys
5. Verify they still work
6. Open preferences
7. Verify custom shortcuts displayed correctly

Expected: Preferences persist across app restarts

**Step 8: Document any issues found**

Create file: `docs/testing/preferences-manual-tests.md` with test results

**Step 9: Commit if all tests pass**

```bash
git add -A
git commit -m "test: verify preferences window functionality"
```

---

## Notes for Implementation

**Key Integration Points:**
- `@AppStorage` automatically persists to UserDefaults
- HotkeyManager needs both trigger and refresh hotkey support
- PreferencesWindow callback `onShortcutChanged` triggers hotkey re-registration
- Silent validation means HotkeyRecorderView stays in recording mode until valid input
- NavigationSplitView requires macOS 13+ (Ventura)

**Testing Focus:**
- Hotkey recording edge cases (no modifiers, system conflicts, duplicates)
- License status display accuracy
- Preferences persistence across app restarts
- Window state management (size, position, singleton)

**Reference Skills:**
- TDD: `${SUPERPOWERS_SKILLS_ROOT}/skills/testing/test-driven-development/SKILL.md`
- Verification: `${SUPERPOWERS_SKILLS_ROOT}/skills/debugging/verification-before-completion/SKILL.md`
