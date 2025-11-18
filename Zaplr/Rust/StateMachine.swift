import Foundation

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
    private let state: ZaplrState

    init() {
        self.state = ZaplrState()
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("🌱 StateMachine.init - self=\(selfAddr)")
    }

    deinit {
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("💀💀💀 StateMachine.deinit - self=\(selfAddr)")
    }

    var selectedIndex: Int {
        return Int(state.selected_index())
    }

    var shortcutStartIndex: Int {
        return Int(state.shortcut_start_index())
    }

    func dispatchShow(elements: [StateElement], selectedIndex: Int, shortcutStartIndex: Int) -> StateDiff {
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("🟢🟢🟢 dispatchShow() - self=\(selfAddr), elements.count=\(elements.count)")

        // Convert Swift arrays to RustVec
        let x = RustVec<Double>()
        let y = RustVec<Double>()
        let width = RustVec<Double>()
        let height = RustVec<Double>()
        let titles = RustVec<RustString>()
        let labels = RustVec<RustString>()

        for element in elements {
            x.push(value: Double(element.frame.origin.x))
            y.push(value: Double(element.frame.origin.y))
            width.push(value: Double(element.frame.size.width))
            height.push(value: Double(element.frame.size.height))
            titles.push(value: RustString(element.title))
            labels.push(value: RustString(element.label))
        }

        let diffBridge = state.dispatch_show_bridge(
            x, y, width, height, titles, labels,
            UInt(selectedIndex),
            UInt(shortcutStartIndex)
        )

        debugLog("    → Rust FFI returned: tag=\(diffBridge.tag), old_index=\(diffBridge.old_index), new_index=\(diffBridge.new_index)")
        let swiftDiff = convertBridgeDiff(diffBridge)
        debugLog("    → Converted to Swift: \(swiftDiff)")
        return swiftDiff
    }

    func dispatchSelectIndex(_ index: Int) -> StateDiff {
        let selfAddr = Unmanaged.passUnretained(self).toOpaque()
        debugLog("🦀🦀🦀 dispatchSelectIndex(\(index)) - self=\(selfAddr)")

        let diffBridge = state.dispatch_select_index_bridge(UInt(index))
        debugLog("    → Rust FFI returned: tag=\(diffBridge.tag), old_index=\(diffBridge.old_index), new_index=\(diffBridge.new_index)")
        let swiftDiff = convertBridgeDiff(diffBridge)
        debugLog("    → Converted to Swift: \(swiftDiff)")
        return swiftDiff
    }

    func dispatchHide() -> StateDiff {
        let diffBridge = state.dispatch_hide_bridge()
        return convertBridgeDiff(diffBridge)
    }

    private func convertBridgeDiff(_ bridge: StateDiffBridge) -> StateDiff {
        switch bridge.tag {
        case 0: return .fullRender
        case 1: return .updateSelection(oldIndex: Int(bridge.old_index), newIndex: Int(bridge.new_index))
        case 2: return .hide
        default: return .hide
        }
    }
}
