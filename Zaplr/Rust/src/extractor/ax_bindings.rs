use std::os::raw::c_void;

// AX API constants
pub const K_AX_HIDDEN_ATTRIBUTE: &str = "AXHidden";
pub const K_AX_ROLE_ATTRIBUTE: &str = "AXRole";
pub const K_AX_TITLE_ATTRIBUTE: &str = "AXTitle";
pub const K_AX_VALUE_ATTRIBUTE: &str = "AXValue";
pub const K_AX_POSITION_ATTRIBUTE: &str = "AXPosition";
pub const K_AX_SIZE_ATTRIBUTE: &str = "AXSize";
pub const K_AX_CHILDREN_ATTRIBUTE: &str = "AXChildren";
pub const K_AX_FOCUSED_WINDOW_ATTRIBUTE: &str = "AXFocusedWindow";
pub const K_AX_DESCRIPTION_ATTRIBUTE: &str = "AXDescription";

#[repr(C)]
#[derive(Debug, Clone, Copy)]
#[allow(dead_code)]
pub enum AXValueType {
    CGPoint = 1,
    CGSize = 2,
    CGRect = 3,
}

pub type AXUIElementRef = *const c_void;
pub type CFStringRef = *const c_void;
#[allow(dead_code)]
pub type CFArrayRef = *const c_void;
pub type CFBooleanRef = *const c_void;
pub type AXValueRef = *const c_void;

#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[allow(dead_code)]
pub enum AXError {
    Success = 0,
    Failure = -25200,
    IllegalArgument = -25201,
    InvalidUIElement = -25202,
    InvalidUIElementObserver = -25203,
    CannotComplete = -25204,
    AttributeUnsupported = -25205,
    ActionUnsupported = -25206,
    NotificationUnsupported = -25207,
    NotImplemented = -25208,
    NotificationAlreadyRegistered = -25209,
    NotificationNotRegistered = -25210,
    APIDisabled = -25211,
    NoValue = -25212,
    ParameterizedAttributeUnsupported = -25213,
    NotEnoughPrecision = -25214,
}

#[link(name = "ApplicationServices", kind = "framework")]
extern "C" {
    pub fn AXUIElementCreateApplication(pid: i32) -> AXUIElementRef;

    pub fn AXUIElementCopyAttributeValue(
        element: AXUIElementRef,
        attribute: CFStringRef,
        value: *mut *const c_void,
    ) -> i32;

    #[allow(dead_code)]
    pub fn AXUIElementCopyAttributeNames(
        element: AXUIElementRef,
        names: *mut CFArrayRef,
    ) -> i32;

    #[allow(dead_code)]
    pub fn AXIsProcessTrusted() -> bool;

    pub fn AXValueGetValue(
        value: AXValueRef,
        type_: AXValueType,
        value_ptr: *mut c_void,
    ) -> bool;
}

// Helper functions
pub unsafe fn get_bool_attribute(element: AXUIElementRef, attribute: &str) -> bool {
    use core_foundation::string::CFString;
    use core_foundation::base::TCFType;

    let attr_name = CFString::new(attribute);
    let mut value: *const c_void = std::ptr::null();

    let result = AXUIElementCopyAttributeValue(
        element,
        attr_name.as_concrete_TypeRef() as CFStringRef,
        &mut value,
    );

    if result == AXError::Success as i32 && !value.is_null() {
        let bool_ref = value as CFBooleanRef;
        core_foundation::boolean::CFBoolean::wrap_under_get_rule(bool_ref as _).into()
    } else {
        false
    }
}

pub unsafe fn get_string_attribute(element: AXUIElementRef, attribute: &str) -> Option<String> {
    use core_foundation::string::CFString;
    use core_foundation::base::TCFType;

    let attr_name = CFString::new(attribute);
    let mut value: *const c_void = std::ptr::null();

    let result = AXUIElementCopyAttributeValue(
        element,
        attr_name.as_concrete_TypeRef() as CFStringRef,
        &mut value,
    );

    if result == AXError::Success as i32 && !value.is_null() {
        let cf_str = CFString::wrap_under_create_rule(value as _);
        Some(cf_str.to_string())
    } else {
        None
    }
}

pub unsafe fn get_array_attribute(element: AXUIElementRef, attribute: &str) -> Option<Vec<AXUIElementRef>> {
    use core_foundation::string::CFString;
    use core_foundation::base::TCFType;
    use core_foundation::array::CFArray;

    let attr_name = CFString::new(attribute);
    let mut value: *const c_void = std::ptr::null();

    let result = AXUIElementCopyAttributeValue(
        element,
        attr_name.as_concrete_TypeRef() as CFStringRef,
        &mut value,
    );

    if result == AXError::Success as i32 && !value.is_null() {
        let cf_array = CFArray::<*const c_void>::wrap_under_create_rule(value as _);
        let elements: Vec<AXUIElementRef> = (0..cf_array.len())
            .filter_map(|i| {
                let ptr = *cf_array.get(i).unwrap() as AXUIElementRef;
                // Children pointers from CFArray are NOT retained
                // They're only valid while the CFArray is alive
                // Return None for null pointers
                if ptr.is_null() {
                    None
                } else {
                    Some(ptr)
                }
            })
            .collect();
        Some(elements)
    } else {
        None
    }
}

pub unsafe fn get_frame(element: AXUIElementRef) -> Option<(f64, f64, f64, f64)> {
    use core_foundation::string::CFString;
    use core_foundation::base::TCFType;

    let mut pos_value: *const c_void = std::ptr::null();
    let mut size_value: *const c_void = std::ptr::null();

    let pos_attr = CFString::new(K_AX_POSITION_ATTRIBUTE);
    let size_attr = CFString::new(K_AX_SIZE_ATTRIBUTE);

    let pos_result = AXUIElementCopyAttributeValue(
        element,
        pos_attr.as_concrete_TypeRef() as CFStringRef,
        &mut pos_value,
    );

    let size_result = AXUIElementCopyAttributeValue(
        element,
        size_attr.as_concrete_TypeRef() as CFStringRef,
        &mut size_value,
    );

    if pos_result == AXError::Success as i32 && size_result == AXError::Success as i32 {
        let mut point = core_graphics::geometry::CGPoint { x: 0.0, y: 0.0 };
        let mut size = core_graphics::geometry::CGSize { width: 0.0, height: 0.0 };

        AXValueGetValue(pos_value as AXValueRef, AXValueType::CGPoint, &mut point as *mut _ as *mut c_void);
        AXValueGetValue(size_value as AXValueRef, AXValueType::CGSize, &mut size as *mut _ as *mut c_void);

        Some((point.x, point.y, size.width, size.height))
    } else {
        None
    }
}
