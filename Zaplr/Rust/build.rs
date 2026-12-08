fn main() {
    println!("cargo:rerun-if-changed=src/bridge.rs");
    // Resolve via the app's LD_RUNPATH_SEARCH_PATHS, not the absolute cargo target path.
    println!("cargo:rustc-cdylib-link-arg=-Wl,-install_name,@rpath/libzaplr.dylib");
    swift_bridge_build::parse_bridges(vec!["src/bridge.rs"]).write_all_concatenated("../Generated/", env!("CARGO_PKG_NAME"));
}
