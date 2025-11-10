// Zaplr Rust library
// Contains both the accessibility extractor and state machine

pub mod extractor;
pub mod state;
pub mod ffi;

// Re-export FFI functions
pub use ffi::search_context_ffi::*;
