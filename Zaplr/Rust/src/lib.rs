#[expect(non_camel_case_types, reason = "swift-bridge copies variant names into Swift, which wants lowercase cases")]
mod bridge;
mod geometry;
mod label_placement;
mod search;
mod spatial_navigation;
