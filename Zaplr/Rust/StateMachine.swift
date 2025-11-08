   
import Foundation

// FFI types matching Rust
private struct ElementFFI {
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let title: UnsafePointer<CChar>
    let label: UnsafePointer<CChar>
}

private struct StateDiffFFIRaw {
    let tag: UInt8
    // CRITICAL: Match Rust's #[repr(C)] padding!
    // Rust adds 7 bytes padding after tag to align old_index to 8-byte boundary
    private let _pad1: UInt8 = 0
    private let _pad2: UInt8 = 0
    private let _pad3: UInt8 = 0
    private let _pad4: UInt8 = 0
    private let _pad5: UInt8 = 0
    private let _pad6: UInt8 = 0
    private let _pad7: UInt8 = 0
    let old_index: UInt
    let new_index: UInt
}

// FFI function declarations
@_silgen_name("state_create")
private func state_create() -> OpaquePointer

@_silgen_name("state_destroy")
private func state_destroy(_ state: OpaquePointer)

@_silgen_name("state_dispatch_show")
private func state_dispatch_show(
    _ state: OpaquePointer,
    _ elements: UnsafePointer<ElementFFI>,
    _ count: UInt,
    _ selectedIndex: UInt,
    _ shortcutStartIndex: UInt,
    _ outDiff: UnsafeMutablePointer<StateDiffFFIRaw>  // OUT PARAMETER
)

@_silgen_name("state_dispatch_select_index")
private func state_dispatch_select_index(
    _ state: OpaquePointer,
    _ index: UInt,
    _ outDiff: UnsafeMutablePointer<StateDiffFFIRaw>  // OUT PARAMETER
)

@_silgen_name("state_dispatch_hide")
private func state_dispatch_hide(
    _ state: OpaquePointer,
    _ outDiff: UnsafeMutablePointer<StateDiffFFIRaw>  // OUT PARAMETER
)

@_silgen_name("state_get_selected_index")
private func state_get_selected_index(_ state: OpaquePointer) -> UInt

@_silgen_name("state_get_shortcut_start_index")
private func state_get_shortcut_start_index(_ state: OpaquePointer) -> UInt

// Swift types
enum StateDiff {
    case fullRender
    case updateSelection(oldIndex: Int, newIndex: Int)
    case hide
}

struct StateElement {
    let frame: CGRect
    let title: String
    let label: String

    init(frame: CGRect, title: String, label: String) {
        self.frame = frame
        self.title = title
        self.label = label
    }
}

class StateMachine {
    private let statePtr: OpaquePointer
    private var elementStorage: [(title: UnsafeMutablePointer<CChar>, label: UnsafeMutablePointer<CChar>)] = []

    init() {
        self.statePtr = state_create()
        let ptrValue = UInt(bitPattern: statePtr)
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("🌱 StateMachine.init - self=\(selfAddr), statePtr=0x\(String(ptrValue, radix: 16))")
    }

    deinit {
        // INSTRUMENTATION: Log deallocation
        let ptrValue = UInt(bitPattern: statePtr)
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("💀💀💀 StateMachine.deinit - self=\(selfAddr), statePtr=0x\(String(ptrValue, radix: 16))")
        debugLog("    → This will call state_destroy and FREE the Rust state")

        // Clean up string storage
        for (title, label) in elementStorage {
            title.deallocate()
            label.deallocate()
        }
        elementStorage.removeAll()

        state_destroy(statePtr)
        debugLog("    → state_destroy completed")
    }

    var selectedIndex: Int {
        return Int(state_get_selected_index(statePtr))
    }

    var shortcutStartIndex: Int {
        return Int(state_get_shortcut_start_index(statePtr))
    }

    func dispatchShow(elements: [StateElement], selectedIndex: Int, shortcutStartIndex: Int) -> StateDiff {
        // Clean up old string storage
        for (title, label) in elementStorage {
            title.deallocate()
            label.deallocate()
        }
        elementStorage.removeAll()

        // PHASE 0: Prepare safe strings - NO strdup yet
        // This creates Swift strings but isolated from C allocations
        let safeStrings: [(title: String, label: String)] = elements.map { element in
            (
                title: element.title.isEmpty ? " " : element.title,
                label: element.label.isEmpty ? " " : element.label
            )
        }

        // PHASE 1: strdup with ZERO Swift allocations
        // withCString scope is minimal, no other Swift operations
        var cStrings: [(title: UnsafeMutablePointer<CChar>, label: UnsafeMutablePointer<CChar>)] = []
        for (title, label) in safeStrings {
            let titleCStr = title.withCString { strdup($0)! }
            let labelCStr = label.withCString { strdup($0)! }
            cStrings.append((titleCStr, labelCStr))
            elementStorage.append((titleCStr, labelCStr))
        }

        // PHASE 2: Build FFI elements
        let ffiElements: [ElementFFI] = elements.enumerated().map { (index, element) in
            ElementFFI(
                x: Double(element.frame.origin.x),
                y: Double(element.frame.origin.y),
                width: Double(element.frame.size.width),
                height: Double(element.frame.size.height),
                title: UnsafePointer(cStrings[index].title),
                label: UnsafePointer(cStrings[index].label)
            )
        }

        // NOW it's safe to log - all C allocations are done
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        let ptrValue = UInt(bitPattern: statePtr)
        debugLog("🟢🟢🟢 dispatchShow() - self=\(selfAddr), statePtr=0x\(String(ptrValue, radix: 16)), elements.count=\(elements.count)")

        var diffRaw = StateDiffFFIRaw(tag: 0, old_index: 0, new_index: 0)
        ffiElements.withUnsafeBufferPointer { buffer in
            withUnsafeMutablePointer(to: &diffRaw) { outPtr in
                state_dispatch_show(
                    statePtr,
                    buffer.baseAddress!,
                    UInt(buffer.count),
                    UInt(selectedIndex),
                    UInt(shortcutStartIndex),
                    outPtr
                )
            }
        }

        debugLog("    → Rust FFI returned: tag=\(diffRaw.tag), old_index=\(diffRaw.old_index), new_index=\(diffRaw.new_index)")
        let swiftDiff = convertFFIDiff(diffRaw)
        debugLog("    → Converted to Swift: \(swiftDiff)")
        return swiftDiff
    }

    func dispatchSelectIndex(_ index: Int) -> StateDiff {
        // INSTRUMENTATION: Check if statePtr is valid BEFORE calling Rust
        let ptrValue = UInt(bitPattern: statePtr)
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("🦀🦀🦀 dispatchSelectIndex(\(index)) - self=\(selfAddr), statePtr=0x\(String(ptrValue, radix: 16))")

        // CRITICAL: Verify pointer is not NULL
        guard ptrValue != 0 else {
            debugLog("❌ CRITICAL: statePtr is NULL before calling Rust!")
            fatalError("StateMachine.statePtr is NULL - this should never happen")
        }

        var diffRaw = StateDiffFFIRaw(tag: 0, old_index: 0, new_index: 0)
        withUnsafeMutablePointer(to: &diffRaw) { outPtr in
            state_dispatch_select_index(statePtr, UInt(index), outPtr)
        }
        debugLog("    → Rust FFI returned: tag=\(diffRaw.tag), old_index=\(diffRaw.old_index), new_index=\(diffRaw.new_index)")
        let swiftDiff = convertFFIDiff(diffRaw)
        debugLog("    → Converted to Swift: \(swiftDiff)")
        return swiftDiff
    }

    func dispatchHide() -> StateDiff {
        var diffRaw = StateDiffFFIRaw(tag: 0, old_index: 0, new_index: 0)
        withUnsafeMutablePointer(to: &diffRaw) { outPtr in
            state_dispatch_hide(statePtr, outPtr)
        }
        return convertFFIDiff(diffRaw)
    }

    private func convertFFIDiff(_ raw: StateDiffFFIRaw) -> StateDiff {
        switch raw.tag {
        case 0: return .fullRender
        case 1: return .updateSelection(oldIndex: Int(raw.old_index), newIndex: Int(raw.new_index))
        case 2: return .hide
        default: return .hide
        }
    }
}
