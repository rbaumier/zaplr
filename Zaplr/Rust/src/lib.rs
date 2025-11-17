// Zaplr Rust library
// Contains both the accessibility extractor and state machine

pub mod extractor;
pub mod state;
pub mod ffi;
pub mod bridge;

// Re-export bridge functions
pub use bridge::*;
