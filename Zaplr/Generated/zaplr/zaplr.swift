public func search_with_context_bridge<GenericIntoRustString: IntoRustString>(_ query: GenericIntoRustString, _ candidates: RustVec<GenericIntoRustString>, _ aliases: RustVec<GenericIntoRustString>, _ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>, _ focused_index: UInt) -> RustVec<UInt32> {
    RustVec(ptr: __swift_bridge__$search_with_context_bridge({ let rustString = query.intoRustString(); rustString.isOwned = false; return rustString.ptr }(), { let val = candidates; val.isOwned = false; return val.ptr }(), { let val = aliases; val.isOwned = false; return val.ptr }(), { let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }(), focused_index))
}
public func spatial_navigation_bridge(_ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>, _ current_index: Int32, _ direction: UInt8) -> Int32 {
    __swift_bridge__$spatial_navigation_bridge({ let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }(), current_index, direction)
}
public func place_labels_bridge(_ screen_width: Double, _ screen_height: Double, _ anchor_x: RustVec<Double>, _ anchor_y: RustVec<Double>, _ icon_width: RustVec<Double>, _ icon_height: RustVec<Double>, _ label_width: RustVec<Double>, _ label_height: RustVec<Double>) -> RustVec<LabelPosition> {
    RustVec(ptr: __swift_bridge__$place_labels_bridge(screen_width, screen_height, { let val = anchor_x; val.isOwned = false; return val.ptr }(), { let val = anchor_y; val.isOwned = false; return val.ptr }(), { let val = icon_width; val.isOwned = false; return val.ptr }(), { let val = icon_height; val.isOwned = false; return val.ptr }(), { let val = label_width; val.isOwned = false; return val.ptr }(), { let val = label_height; val.isOwned = false; return val.ptr }()))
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



