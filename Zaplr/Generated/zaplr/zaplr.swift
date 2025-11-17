public func search_with_context_bridge<GenericIntoRustString: IntoRustString>(_ query: GenericIntoRustString, _ candidates: RustVec<GenericIntoRustString>, _ rects_x: RustVec<Double>, _ rects_y: RustVec<Double>, _ rects_width: RustVec<Double>, _ rects_height: RustVec<Double>, _ focused_index: UInt) -> RustVec<UInt32> {
    RustVec(ptr: __swift_bridge__$search_with_context_bridge({ let rustString = query.intoRustString(); rustString.isOwned = false; return rustString.ptr }(), { let val = candidates; val.isOwned = false; return val.ptr }(), { let val = rects_x; val.isOwned = false; return val.ptr }(), { let val = rects_y; val.isOwned = false; return val.ptr }(), { let val = rects_width; val.isOwned = false; return val.ptr }(), { let val = rects_height; val.isOwned = false; return val.ptr }(), focused_index))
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


