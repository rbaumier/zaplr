/// Centralized logging for all Rust modules.
/// No-op when `debug-logging` feature is not enabled.
#[cfg(feature = "debug-logging")]
pub fn rust_log(msg: &str) {
    use std::fs::OpenOptions;
    use std::io::Write;

    const LOG_PATH: &str = "/tmp/zaplr-rust-debug.log";

    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open(LOG_PATH)
    {
        let timestamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_secs())
            .unwrap_or(0);
        let _ = writeln!(file, "[{}] {}", timestamp, msg);
    }
}

#[cfg(not(feature = "debug-logging"))]
#[inline(always)]
pub fn rust_log(_msg: &str) {}
