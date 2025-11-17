fn main() {
    let bridge_files = vec!["src/bridge/mod.rs"];

    for file in &bridge_files {
        println!("cargo:rerun-if-changed={}", file);
    }

    swift_bridge_build::parse_bridges(bridge_files)
        .write_all_concatenated("../Generated/", env!("CARGO_PKG_NAME"));
}
