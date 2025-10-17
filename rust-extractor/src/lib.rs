mod ax_bindings;
mod ax_objc;

#[no_mangle]
pub extern "C" fn zaplr_test_connection() -> i32 {
    println!("🦀 Rust library connected successfully!");
    42
}
