use objc2::rc::autoreleasepool;
use std::os::raw::c_void;

// Core Foundation memory management functions
#[link(name = "CoreFoundation", kind = "framework")]
extern "C" {
    fn CFRetain(cf: *const c_void) -> *const c_void;
    fn CFRelease(cf: *const c_void);
}

/// Wrapper for AXUIElement using Core Foundation memory management
///
/// AXUIElement is a Core Foundation type, NOT an Objective-C object.
/// We must use CFRetain/CFRelease, not objc_retain/objc_release.
#[derive(Debug)]
pub struct AXElement {
    // Raw pointer to AXUIElement (Core Foundation type)
    inner: *const c_void,
}

impl AXElement {
    /// Creates an AXElement from a retained pointer (+1 retain count)
    /// Use with functions that return retained objects (e.g., AXUIElementCopy*)
    /// Does NOT call CFRetain - assumes ownership of the provided retained reference
    pub fn from_retained(ptr: *const c_void) -> Option<Self> {
        if ptr.is_null() {
            return None;
        }

        // Take ownership without retaining (already retained by caller)
        Some(Self { inner: ptr })
    }

    /// Creates an AXElement from an unretained pointer
    /// Calls CFRetain to create a new ownership
    #[allow(dead_code)]
    pub fn from_unretained(ptr: *const c_void) -> Option<Self> {
        if ptr.is_null() {
            return None;
        }

        unsafe {
            // Retain to create our own ownership
            CFRetain(ptr);
            Some(Self { inner: ptr })
        }
    }

    /// Returns the raw pointer (does not transfer ownership)
    pub fn as_ptr(&self) -> *const c_void {
        self.inner
    }
}

impl Clone for AXElement {
    fn clone(&self) -> Self {
        unsafe {
            // CFRetain for new ownership
            CFRetain(self.inner);
            Self { inner: self.inner }
        }
    }
}

impl Drop for AXElement {
    fn drop(&mut self) {
        unsafe {
            // CFRelease when dropping
            CFRelease(self.inner);
        }
    }
}

// AXElement is Send because Core Foundation types are thread-safe
unsafe impl Send for AXElement {}

/// Execute code within an Objective-C autorelease pool
/// This is CRITICAL to prevent memory leaks with Objective-C APIs
pub fn with_autorelease_pool<F, R>(f: F) -> R
where
    F: FnOnce() -> R,
{
    autoreleasepool(|_| f())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_null_pointer() {
        let element = AXElement::from_retained(std::ptr::null());
        assert!(element.is_none());
    }
}
