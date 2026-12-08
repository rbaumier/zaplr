public func spatial_navigation_bridge(_ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>, _ current_index: Optional<UInt>, _ direction: NavigationDirection) -> Optional<UInt> {
    __swift_bridge__$spatial_navigation_bridge({ let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }(), current_index.intoFfiRepr(), direction.intoFfiRepr()).intoSwiftRepr()
}
public func place_labels_bridge(_ screen_width: Double, _ screen_height: Double, _ anchor_x: RustVec<Double>, _ anchor_y: RustVec<Double>, _ icon_width: RustVec<Double>, _ icon_height: RustVec<Double>, _ label_width: RustVec<Double>, _ label_height: RustVec<Double>) -> RustVec<LabelPosition> {
    RustVec(ptr: __swift_bridge__$place_labels_bridge(screen_width, screen_height, { let val = anchor_x; val.isOwned = false; return val.ptr }(), { let val = anchor_y; val.isOwned = false; return val.ptr }(), { let val = icon_width; val.isOwned = false; return val.ptr }(), { let val = icon_height; val.isOwned = false; return val.ptr }(), { let val = label_width; val.isOwned = false; return val.ptr }(), { let val = label_height; val.isOwned = false; return val.ptr }()))
}
public enum NavigationDirection {
    case up
    case down
    case left
    case right
}
extension NavigationDirection {
    func intoFfiRepr() -> __swift_bridge__$NavigationDirection {
        switch self {
            case NavigationDirection.up:
                return __swift_bridge__$NavigationDirection(tag: __swift_bridge__$NavigationDirection$up)
            case NavigationDirection.down:
                return __swift_bridge__$NavigationDirection(tag: __swift_bridge__$NavigationDirection$down)
            case NavigationDirection.left:
                return __swift_bridge__$NavigationDirection(tag: __swift_bridge__$NavigationDirection$left)
            case NavigationDirection.right:
                return __swift_bridge__$NavigationDirection(tag: __swift_bridge__$NavigationDirection$right)
        }
    }
}
extension __swift_bridge__$NavigationDirection {
    func intoSwiftRepr() -> NavigationDirection {
        switch self.tag {
            case __swift_bridge__$NavigationDirection$up:
                return NavigationDirection.up
            case __swift_bridge__$NavigationDirection$down:
                return NavigationDirection.down
            case __swift_bridge__$NavigationDirection$left:
                return NavigationDirection.left
            case __swift_bridge__$NavigationDirection$right:
                return NavigationDirection.right
            default:
                fatalError("Unreachable")
        }
    }
}
extension __swift_bridge__$Option$NavigationDirection {
    @inline(__always)
    func intoSwiftRepr() -> Optional<NavigationDirection> {
        if self.is_some {
            return self.val.intoSwiftRepr()
        } else {
            return nil
        }
    }
    @inline(__always)
    static func fromSwiftRepr(_ val: Optional<NavigationDirection>) -> __swift_bridge__$Option$NavigationDirection {
        if let v = val {
            return __swift_bridge__$Option$NavigationDirection(is_some: true, val: v.intoFfiRepr())
        } else {
            return __swift_bridge__$Option$NavigationDirection(is_some: false, val: __swift_bridge__$NavigationDirection())
        }
    }
}
extension NavigationDirection: Vectorizable {
    public static func vecOfSelfNew() -> UnsafeMutableRawPointer {
        __swift_bridge__$Vec_NavigationDirection$new()
    }

    public static func vecOfSelfFree(vecPtr: UnsafeMutableRawPointer) {
        __swift_bridge__$Vec_NavigationDirection$drop(vecPtr)
    }

    public static func vecOfSelfPush(vecPtr: UnsafeMutableRawPointer, value: Self) {
        __swift_bridge__$Vec_NavigationDirection$push(vecPtr, value.intoFfiRepr())
    }

    public static func vecOfSelfPop(vecPtr: UnsafeMutableRawPointer) -> Optional<Self> {
        let maybeEnum = __swift_bridge__$Vec_NavigationDirection$pop(vecPtr)
        return maybeEnum.intoSwiftRepr()
    }

    public static func vecOfSelfGet(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<Self> {
        let maybeEnum = __swift_bridge__$Vec_NavigationDirection$get(vecPtr, index)
        return maybeEnum.intoSwiftRepr()
    }

    public static func vecOfSelfGetMut(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<Self> {
        let maybeEnum = __swift_bridge__$Vec_NavigationDirection$get_mut(vecPtr, index)
        return maybeEnum.intoSwiftRepr()
    }

    public static func vecOfSelfAsPtr(vecPtr: UnsafeMutableRawPointer) -> UnsafePointer<Self> {
        UnsafePointer<Self>(OpaquePointer(__swift_bridge__$Vec_NavigationDirection$as_ptr(vecPtr)))
    }

    public static func vecOfSelfLen(vecPtr: UnsafeMutableRawPointer) -> UInt {
        __swift_bridge__$Vec_NavigationDirection$len(vecPtr)
    }
}

public class RustSearchIndex: RustSearchIndexRefMut {
    var isOwned: Bool = true

    public override init(ptr: UnsafeMutableRawPointer) {
        super.init(ptr: ptr)
    }

    deinit {
        if isOwned {
            __swift_bridge__$RustSearchIndex$_free(ptr)
        }
    }
}
extension RustSearchIndex {
    public convenience init<GenericIntoRustString: IntoRustString>(_ titles: RustVec<GenericIntoRustString>, _ aliases: RustVec<GenericIntoRustString>, _ alias_counts: RustVec<UInt>, _ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>) {
        self.init(ptr: __swift_bridge__$RustSearchIndex$new({ let val = titles; val.isOwned = false; return val.ptr }(), { let val = aliases; val.isOwned = false; return val.ptr }(), { let val = alias_counts; val.isOwned = false; return val.ptr }(), { let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }()))
    }
}
public class RustSearchIndexRefMut: RustSearchIndexRef {
    public override init(ptr: UnsafeMutableRawPointer) {
        super.init(ptr: ptr)
    }
}
public class RustSearchIndexRef {
    var ptr: UnsafeMutableRawPointer

    public init(ptr: UnsafeMutableRawPointer) {
        self.ptr = ptr
    }
}
extension RustSearchIndexRef {
    public func search<GenericToRustStr: ToRustStr>(_ query: GenericToRustStr) -> RustVec<UInt> {
        return query.toRustStr({ queryAsRustStr in
            RustVec(ptr: __swift_bridge__$RustSearchIndex$search(ptr, queryAsRustStr))
        })
    }
}
extension RustSearchIndex: Vectorizable {
    public static func vecOfSelfNew() -> UnsafeMutableRawPointer {
        __swift_bridge__$Vec_RustSearchIndex$new()
    }

    public static func vecOfSelfFree(vecPtr: UnsafeMutableRawPointer) {
        __swift_bridge__$Vec_RustSearchIndex$drop(vecPtr)
    }

    public static func vecOfSelfPush(vecPtr: UnsafeMutableRawPointer, value: RustSearchIndex) {
        __swift_bridge__$Vec_RustSearchIndex$push(vecPtr, {value.isOwned = false; return value.ptr;}())
    }

    public static func vecOfSelfPop(vecPtr: UnsafeMutableRawPointer) -> Optional<Self> {
        let pointer = __swift_bridge__$Vec_RustSearchIndex$pop(vecPtr)
        if pointer == nil {
            return nil
        } else {
            return (RustSearchIndex(ptr: pointer!) as! Self)
        }
    }

    public static func vecOfSelfGet(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<RustSearchIndexRef> {
        let pointer = __swift_bridge__$Vec_RustSearchIndex$get(vecPtr, index)
        if pointer == nil {
            return nil
        } else {
            return RustSearchIndexRef(ptr: pointer!)
        }
    }

    public static func vecOfSelfGetMut(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<RustSearchIndexRefMut> {
        let pointer = __swift_bridge__$Vec_RustSearchIndex$get_mut(vecPtr, index)
        if pointer == nil {
            return nil
        } else {
            return RustSearchIndexRefMut(ptr: pointer!)
        }
    }

    public static func vecOfSelfAsPtr(vecPtr: UnsafeMutableRawPointer) -> UnsafePointer<RustSearchIndexRef> {
        UnsafePointer<RustSearchIndexRef>(OpaquePointer(__swift_bridge__$Vec_RustSearchIndex$as_ptr(vecPtr)))
    }

    public static func vecOfSelfLen(vecPtr: UnsafeMutableRawPointer) -> UInt {
        __swift_bridge__$Vec_RustSearchIndex$len(vecPtr)
    }
}


public class LabelPosition: LabelPositionRefMut {
    var isOwned: Bool = true

    public override init(ptr: UnsafeMutableRawPointer) {
        super.init(ptr: ptr)
    }

    deinit {
        if isOwned {
            __swift_bridge__$LabelPosition$_free(ptr)
        }
    }
}
public class LabelPositionRefMut: LabelPositionRef {
    public override init(ptr: UnsafeMutableRawPointer) {
        super.init(ptr: ptr)
    }
}
public class LabelPositionRef {
    var ptr: UnsafeMutableRawPointer

    public init(ptr: UnsafeMutableRawPointer) {
        self.ptr = ptr
    }
}
extension LabelPositionRef {
    public func x() -> Double {
        __swift_bridge__$LabelPosition$x(ptr)
    }

    public func y() -> Double {
        __swift_bridge__$LabelPosition$y(ptr)
    }

    public func is_default_position() -> Bool {
        __swift_bridge__$LabelPosition$is_default_position(ptr)
    }
}
extension LabelPosition: Vectorizable {
    public static func vecOfSelfNew() -> UnsafeMutableRawPointer {
        __swift_bridge__$Vec_LabelPosition$new()
    }

    public static func vecOfSelfFree(vecPtr: UnsafeMutableRawPointer) {
        __swift_bridge__$Vec_LabelPosition$drop(vecPtr)
    }

    public static func vecOfSelfPush(vecPtr: UnsafeMutableRawPointer, value: LabelPosition) {
        __swift_bridge__$Vec_LabelPosition$push(vecPtr, {value.isOwned = false; return value.ptr;}())
    }

    public static func vecOfSelfPop(vecPtr: UnsafeMutableRawPointer) -> Optional<Self> {
        let pointer = __swift_bridge__$Vec_LabelPosition$pop(vecPtr)
        if pointer == nil {
            return nil
        } else {
            return (LabelPosition(ptr: pointer!) as! Self)
        }
    }

    public static func vecOfSelfGet(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<LabelPositionRef> {
        let pointer = __swift_bridge__$Vec_LabelPosition$get(vecPtr, index)
        if pointer == nil {
            return nil
        } else {
            return LabelPositionRef(ptr: pointer!)
        }
    }

    public static func vecOfSelfGetMut(vecPtr: UnsafeMutableRawPointer, index: UInt) -> Optional<LabelPositionRefMut> {
        let pointer = __swift_bridge__$Vec_LabelPosition$get_mut(vecPtr, index)
        if pointer == nil {
            return nil
        } else {
            return LabelPositionRefMut(ptr: pointer!)
        }
    }

    public static func vecOfSelfAsPtr(vecPtr: UnsafeMutableRawPointer) -> UnsafePointer<LabelPositionRef> {
        UnsafePointer<LabelPositionRef>(OpaquePointer(__swift_bridge__$Vec_LabelPosition$as_ptr(vecPtr)))
    }

    public static func vecOfSelfLen(vecPtr: UnsafeMutableRawPointer) -> UInt {
        __swift_bridge__$Vec_LabelPosition$len(vecPtr)
    }
}



