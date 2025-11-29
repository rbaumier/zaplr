public func search_with_context_bridge<GenericIntoRustString: IntoRustString>(_ query: GenericIntoRustString, _ candidates: RustVec<GenericIntoRustString>, _ aliases: RustVec<GenericIntoRustString>, _ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>, _ focused_index: UInt) -> RustVec<UInt32> {
    RustVec(ptr: __swift_bridge__$search_with_context_bridge({ let rustString = query.intoRustString(); rustString.isOwned = false; return rustString.ptr }(), { let val = candidates; val.isOwned = false; return val.ptr }(), { let val = aliases; val.isOwned = false; return val.ptr }(), { let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }(), focused_index))
}
public func spatial_navigation_bridge(_ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>, _ current_index: Int32, _ direction: UInt8) -> Int32 {
    __swift_bridge__$spatial_navigation_bridge({ let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }(), current_index, direction)
}
public struct ContextRect {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double,y: Double,width: Double,height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    @inline(__always)
    func intoFfiRepr() -> __swift_bridge__$ContextRect {
        { let val = self; return __swift_bridge__$ContextRect(x: val.x, y: val.y, width: val.width, height: val.height); }()
    }
}
extension __swift_bridge__$ContextRect {
    @inline(__always)
    func intoSwiftRepr() -> ContextRect {
        { let val = self; return ContextRect(x: val.x, y: val.y, width: val.width, height: val.height); }()
    }
}
extension __swift_bridge__$Option$ContextRect {
    @inline(__always)
    func intoSwiftRepr() -> Optional<ContextRect> {
        if self.is_some {
            return self.val.intoSwiftRepr()
        } else {
            return nil
        }
    }

    @inline(__always)
    static func fromSwiftRepr(_ val: Optional<ContextRect>) -> __swift_bridge__$Option$ContextRect {
        if let v = val {
            return __swift_bridge__$Option$ContextRect(is_some: true, val: v.intoFfiRepr())
        } else {
            return __swift_bridge__$Option$ContextRect(is_some: false, val: __swift_bridge__$ContextRect())
        }
    }
}
public struct ContextMatchResult {
    public var candidate_index: UInt32
    public var score: Int32

    public init(candidate_index: UInt32,score: Int32) {
        self.candidate_index = candidate_index
        self.score = score
    }

    @inline(__always)
    func intoFfiRepr() -> __swift_bridge__$ContextMatchResult {
        { let val = self; return __swift_bridge__$ContextMatchResult(candidate_index: val.candidate_index, score: val.score); }()
    }
}
extension __swift_bridge__$ContextMatchResult {
    @inline(__always)
    func intoSwiftRepr() -> ContextMatchResult {
        { let val = self; return ContextMatchResult(candidate_index: val.candidate_index, score: val.score); }()
    }
}
extension __swift_bridge__$Option$ContextMatchResult {
    @inline(__always)
    func intoSwiftRepr() -> Optional<ContextMatchResult> {
        if self.is_some {
            return self.val.intoSwiftRepr()
        } else {
            return nil
        }
    }

    @inline(__always)
    static func fromSwiftRepr(_ val: Optional<ContextMatchResult>) -> __swift_bridge__$Option$ContextMatchResult {
        if let v = val {
            return __swift_bridge__$Option$ContextMatchResult(is_some: true, val: v.intoFfiRepr())
        } else {
            return __swift_bridge__$Option$ContextMatchResult(is_some: false, val: __swift_bridge__$ContextMatchResult())
        }
    }
}
public struct StateDiffBridge {
    public var tag: UInt8
    public var old_index: UInt
    public var new_index: UInt

    public init(tag: UInt8,old_index: UInt,new_index: UInt) {
        self.tag = tag
        self.old_index = old_index
        self.new_index = new_index
    }

    @inline(__always)
    func intoFfiRepr() -> __swift_bridge__$StateDiffBridge {
        { let val = self; return __swift_bridge__$StateDiffBridge(tag: val.tag, old_index: val.old_index, new_index: val.new_index); }()
    }
}
extension __swift_bridge__$StateDiffBridge {
    @inline(__always)
    func intoSwiftRepr() -> StateDiffBridge {
        { let val = self; return StateDiffBridge(tag: val.tag, old_index: val.old_index, new_index: val.new_index); }()
    }
}
extension __swift_bridge__$Option$StateDiffBridge {
    @inline(__always)
    func intoSwiftRepr() -> Optional<StateDiffBridge> {
        if self.is_some {
            return self.val.intoSwiftRepr()
        } else {
            return nil
        }
    }

    @inline(__always)
    static func fromSwiftRepr(_ val: Optional<StateDiffBridge>) -> __swift_bridge__$Option$StateDiffBridge {
        if let v = val {
            return __swift_bridge__$Option$StateDiffBridge(is_some: true, val: v.intoFfiRepr())
        } else {
            return __swift_bridge__$Option$StateDiffBridge(is_some: false, val: __swift_bridge__$StateDiffBridge())
        }
    }
}

public class ZaplrState: ZaplrStateRefMut {
    var isOwned: Bool = true

    public override init(ptr: UnsafeMutableRawPointer) {
        super.init(ptr: ptr)
    }

    deinit {
        if isOwned {
            __swift_bridge__$ZaplrState$_free(ptr)
        }
    }
}
extension ZaplrState {
    public convenience init() {
        self.init(ptr: __swift_bridge__$ZaplrState$new())
    }
}
public class ZaplrStateRefMut: ZaplrStateRef {
    public override init(ptr: UnsafeMutableRawPointer) {
        super.init(ptr: ptr)
    }
}
extension ZaplrStateRefMut {
    public func dispatch_show_bridge<GenericIntoRustString: IntoRustString>(_ x: RustVec<Double>, _ y: RustVec<Double>, _ width: RustVec<Double>, _ height: RustVec<Double>, _ titles: RustVec<GenericIntoRustString>, _ labels: RustVec<GenericIntoRustString>, _ selected_index: UInt, _ shortcut_start_index: UInt) -> StateDiffBridge {
        __swift_bridge__$ZaplrState$dispatch_show_bridge(ptr, { let val = x; val.isOwned = false; return val.ptr }(), { let val = y; val.isOwned = false; return val.ptr }(), { let val = width; val.isOwned = false; return val.ptr }(), { let val = height; val.isOwned = false; return val.ptr }(), { let val = titles; val.isOwned = false; return val.ptr }(), { let val = labels; val.isOwned = false; return val.ptr }(), selected_index, shortcut_start_index).intoSwiftRepr()
    }

    public func dispatch_select_index_bridge(_ index: UInt) -> StateDiffBridge {
        __swift_bridge__$ZaplrState$dispatch_select_index_bridge(ptr, index).intoSwiftRepr()
    }

    public func dispatch_hide_bridge() -> StateDiffBridge {
        __swift_bridge__$ZaplrState$dispatch_hide_bridge(ptr).intoSwiftRepr()
    }
}
public class ZaplrStateRef {
    var ptr: UnsafeMutableRawPointer

    public init(ptr: UnsafeMutableRawPointer) {
        self.ptr = ptr
    }
}
extension ZaplrStateRef {
    public func selected_index() -> UInt {
        __swift_bridge__$ZaplrState$selected_index(ptr)
    }

    public func shortcut_start_index() -> UInt {
        __swift_bridge__$ZaplrState$shortcut_start_index(ptr)
    }

    public func is_showing() -> Bool {
        __swift_bridge__$ZaplrState$is_showing(ptr)
    }
}
extension ZaplrState: Vectorizable {
    public static func vecOfSelfNew() -> UnsafeMutableRawPointer {
        __swift_bridge__$Vec_ZaplrState$new()
    }

    public static func vecOfSelfFree(vecPtr: UnsafeMutableRawPointer) {
        __swift_bridge__$Vec_ZaplrState$drop(vecPtr)
    }

    public static func vecOfSelfPush(vecPtr: UnsafeMutableRawPointer, value: ZaplrState) {
        __swift_bridge__$Vec_ZaplrState$push(vecPtr, {value.isOwned = false; return value.ptr;}())
    }

    public static func vecOfSelfPop(vecPtr: UnsafeMutableRawPointer) -> Optional<Self> {
        let pointer = __swift_bridge__$Vec_ZaplrState$pop(vecPtr)
        if pointer == nil {
            return nil
        } else {
            return (ZaplrState(ptr: pointer!) as! Self)
        }
    }

    public static func vecOfSelfGet(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<ZaplrStateRef> {
        let pointer = __swift_bridge__$Vec_ZaplrState$get(vecPtr, index)
        if pointer == nil {
            return nil
        } else {
            return ZaplrStateRef(ptr: pointer!)
        }
    }

    public static func vecOfSelfGetMut(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<ZaplrStateRefMut> {
        let pointer = __swift_bridge__$Vec_ZaplrState$get_mut(vecPtr, index)
        if pointer == nil {
            return nil
        } else {
            return ZaplrStateRefMut(ptr: pointer!)
        }
    }

    public static func vecOfSelfAsPtr(vecPtr: UnsafeMutableRawPointer) -> UnsafePointer<ZaplrStateRef> {
        UnsafePointer<ZaplrStateRef>(OpaquePointer(__swift_bridge__$Vec_ZaplrState$as_ptr(vecPtr)))
    }

    public static func vecOfSelfLen(vecPtr: UnsafeMutableRawPointer) -> UInt {
        __swift_bridge__$Vec_ZaplrState$len(vecPtr)
    }
}



