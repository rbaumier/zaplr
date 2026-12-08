#[expect(non_camel_case_types, reason = "swift-bridge copies variant names into Swift, which wants lowercase cases")]
#[expect(clippy::ptr_as_ptr, clippy::unnecessary_cast, reason = "swift-bridge's generated code for the opaque RustSearchIndex")]
mod bridge;
mod geometry;
mod label_placement;
mod search;
mod spatial_navigation;
