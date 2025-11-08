//! FFI Safety Wrappers
//!
//! This module provides safe abstractions over common FFI unsafe operations.
//! It encapsulates pointer manipulation, ownership transfer, and validation
//! to reduce the surface area of unsafe code in FFI functions.
//!
//! # Safety Principles
//!
//! - All pointers are validated before dereferencing
//! - Ownership transfer is explicit and documented
//! - Type safety is preserved through generic wrappers
//! - Null pointer handling is consistent

use std::marker::PhantomData;
use std::ptr;

/// Safe wrapper for opaque FFI pointers with type information
///
/// This wrapper provides type-safe access to opaque pointers passed through FFI.
/// It validates pointers before dereferencing and preserves type information.
///
/// # Safety
///
/// The caller must ensure that:
/// - The pointer was created by `into_opaque()` or `Box::into_raw()`
/// - The pointer has not been freed
/// - The pointer points to valid memory of type T
#[allow(dead_code)]
pub struct OpaquePtr<T> {
    ptr: *mut T,
    _marker: PhantomData<T>,
}

#[allow(dead_code)]
impl<T> OpaquePtr<T> {
    /// Create an opaque pointer wrapper from a raw pointer
    ///
    /// # Safety
    ///
    /// The pointer must be valid and point to initialized memory of type T.
    /// The caller must ensure the pointer was created appropriately (e.g., via Box::into_raw).
    pub unsafe fn from_raw(ptr: *mut T) -> Option<Self> {
        if ptr.is_null() {
            None
        } else {
            Some(Self {
                ptr,
                _marker: PhantomData,
            })
        }
    }

    /// Create an opaque pointer from a boxed value
    ///
    /// Transfers ownership of the boxed value to the FFI boundary.
    /// The caller must ensure `free_opaque()` is called to reclaim ownership.
    pub fn from_box(value: Box<T>) -> *mut T {
        Box::into_raw(value)
    }

    /// Get a mutable reference to the wrapped value
    ///
    /// # Safety
    ///
    /// The pointer must still be valid (not freed).
    pub unsafe fn as_mut(&mut self) -> &mut T {
        &mut *self.ptr
    }

    /// Get a reference to the wrapped value
    ///
    /// # Safety
    ///
    /// The pointer must still be valid (not freed).
    pub unsafe fn as_ref(&self) -> &T {
        &*self.ptr
    }

    /// Consume the wrapper and reclaim ownership as a Box
    ///
    /// # Safety
    ///
    /// This must only be called once per pointer. The pointer will be freed
    /// when the returned Box is dropped.
    pub unsafe fn into_box(self) -> Box<T> {
        Box::from_raw(self.ptr)
    }

    /// Get the raw pointer (does not transfer ownership)
    pub fn as_ptr(&self) -> *mut T {
        self.ptr
    }
}

/// Safe wrapper for Vec ownership transfer across FFI
///
/// Encapsulates the unsafe operations required to transfer ownership of a Vec
/// to C code and later reclaim it for cleanup.
#[allow(dead_code)]
pub struct VecHandle<T> {
    ptr: *mut T,
    len: usize,
    cap: usize,
}

#[allow(dead_code)]
impl<T> VecHandle<T> {
    /// Create a VecHandle from a Vec, transferring ownership
    ///
    /// Returns a raw pointer and the handle for later cleanup.
    pub fn from_vec(mut vec: Vec<T>) -> (*mut T, usize, Self) {
        vec.shrink_to_fit(); // Ensure capacity == length
        let ptr = vec.as_mut_ptr();
        let len = vec.len();
        let cap = vec.capacity();
        std::mem::forget(vec); // Prevent drop

        let handle = Self { ptr, len, cap };
        (ptr, len, handle)
    }

    /// Reclaim ownership of the Vec
    ///
    /// # Safety
    ///
    /// - The pointer must not have been modified or freed
    /// - This must only be called once per handle
    pub unsafe fn into_vec(self) -> Vec<T> {
        Vec::from_raw_parts(self.ptr, self.len, self.cap)
    }
}

/// Safe helper for freeing Vec allocated by Rust
///
/// # Safety
///
/// - The pointer must have been created by Vec::as_mut_ptr() or similar
/// - The length and capacity must match the original Vec
/// - This must only be called once per pointer
pub unsafe fn free_vec<T>(ptr: *mut T, len: usize) {
    if !ptr.is_null() {
        let _ = Vec::from_raw_parts(ptr, len, len);
    }
}

/// Safe helper for dereferencing a mutable opaque pointer
///
/// # Safety
///
/// - The pointer must be valid and point to initialized T
/// - The pointer must not be aliased
pub unsafe fn deref_opaque<T>(ptr: *mut std::ffi::c_void) -> Option<&'static mut T> {
    if ptr.is_null() {
        None
    } else {
        Some(&mut *(ptr as *mut T))
    }
}

/// Safe helper for writing to an output pointer
///
/// # Safety
///
/// - The pointer must be valid and writable
/// - The pointer must not be null
pub unsafe fn write_output<T>(ptr: *mut T, value: T) -> Result<(), &'static str> {
    if ptr.is_null() {
        Err("Output pointer is null")
    } else {
        ptr::write(ptr, value);
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_opaque_ptr_roundtrip() {
        let value = Box::new(42i32);
        let raw = OpaquePtr::from_box(value);

        unsafe {
            let wrapper = OpaquePtr::from_raw(raw).unwrap();
            assert_eq!(*wrapper.as_ref(), 42);
            let recovered = wrapper.into_box();
            assert_eq!(*recovered, 42);
        }
    }

    #[test]
    fn test_opaque_ptr_null() {
        unsafe {
            let wrapper: Option<OpaquePtr<i32>> = OpaquePtr::from_raw(ptr::null_mut());
            assert!(wrapper.is_none());
        }
    }

    #[test]
    fn test_vec_handle_roundtrip() {
        let vec = vec![1, 2, 3, 4, 5];
        let (ptr, len, handle) = VecHandle::from_vec(vec);

        unsafe {
            let mut recovered = handle.into_vec();
            assert_eq!(recovered, vec![1, 2, 3, 4, 5]);
            assert_eq!(ptr, recovered.as_mut_ptr());
            assert_eq!(len, 5);
        }
    }

    #[test]
    fn test_free_vec_null() {
        unsafe {
            free_vec::<i32>(ptr::null_mut(), 0); // Should not panic
        }
    }

    #[test]
    fn test_write_output() {
        let mut output: i32 = 0;
        unsafe {
            let result = write_output(&mut output as *mut i32, 42);
            assert!(result.is_ok());
            assert_eq!(output, 42);
        }
    }

    #[test]
    fn test_write_output_null() {
        unsafe {
            let result = write_output(ptr::null_mut(), 42i32);
            assert!(result.is_err());
        }
    }
}
