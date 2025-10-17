use objc2::rc::{Retained, autoreleasepool};
use objc2_foundation::NSObject;
use std::os::raw::c_void;

/// Wrapper for AXUIElement using objc2 for proper Objective-C memory management
///
/// objc2 automatically manages retain/release via its Retained<T> system
#[derive(Debug)]
pub struct AXElement {
    // Uses Retained to automatically manage reference counting
    inner: Retained<NSObject>,
}

impl AXElement {
    /// Creates an AXElement from a retained pointer (+1 retain count)
    /// Use with functions that return retained objects (e.g., AXUIElementCopy*)
    pub fn from_retained(ptr: *const c_void) -> Option<Self> {
        if ptr.is_null() {
            return None;
        }

        unsafe {
            // Take ownership of the retained pointer
            let obj = ptr as *mut NSObject;
            Some(Self {
                inner: Retained::retain(obj).expect("Failed to retain AXUIElement"),
            })
        }
    }

    /// Creates an AXElement from an unretained pointer
    /// Automatically calls retain via Retained
    pub fn from_unretained(ptr: *const c_void) -> Option<Self> {
        if ptr.is_null() {
            return None;
        }

        unsafe {
            let obj = ptr as *mut NSObject;
            // Retained::retain automatically calls objc_retain
            match Retained::retain(obj) {
                Some(retained) => Some(Self { inner: retained }),
                None => None,
            }
        }
    }

    /// Returns the raw pointer (does not transfer ownership)
    pub fn as_ptr(&self) -> *const c_void {
        Retained::as_ptr(&self.inner) as *const c_void
    }
}

impl Clone for AXElement {
    fn clone(&self) -> Self {
        // Retained::clone automatically calls objc_retain
        Self {
            inner: self.inner.clone(),
        }
    }
}

// AXElement is Send because objc2's Retained properly handles reference counting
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
