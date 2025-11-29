// Zaplr Rust library
// Contains both the accessibility extractor and state machine

pub mod common;
pub mod extractor;
pub mod state;
pub mod bridge;
pub mod spatial_navigation;

// Re-export bridge functions
pub use bridge::*;
