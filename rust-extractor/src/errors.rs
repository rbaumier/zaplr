//! Error types for UI element extraction
//!
//! This module provides structured error types for the accessibility element extraction process.
//! Instead of generic string errors, it offers specific error variants with rich context for
//! better error handling and recovery strategies.
//!
//! # Examples
//!
//! ## Basic error handling
//!
//! ```ignore
//! use zaplr_ax::errors::ExtractionError;
//!
//! fn process_extraction(result: Result<Vec<Element>, ExtractionError>) {
//!     match result {
//!         Ok(elements) => println!("Extracted {} elements", elements.len()),
//!         Err(e) if e.is_recoverable() => {
//!             eprintln!("Recoverable error ({}): {}", e.severity(), e);
//!             // Retry logic here
//!         },
//!         Err(e) => {
//!             eprintln!("Fatal error: {}", e);
//!             // Graceful degradation
//!         }
//!     }
//! }
//! ```
//!
//! ## Checking error properties
//!
//! ```ignore
//! use zaplr_ax::errors::{ExtractionError, ErrorSeverity};
//!
//! let error = ExtractionError::NoFocusedWindow { pid: 1234 };
//!
//! assert_eq!(error.pid(), Some(1234));
//! assert!(error.is_recoverable());
//! assert_eq!(error.severity(), ErrorSeverity::Medium);
//! ```

use std::fmt;

/// Errors that can occur during UI element extraction
///
/// Each variant provides specific context about what went wrong, enabling
/// targeted error handling and recovery strategies.
#[derive(Debug, Clone, PartialEq)]
pub enum ExtractionError {
    /// Failed to create AX element for the given process
    InvalidProcess {
        pid: i32,
        reason: String,
    },
    /// No focused window found for the application
    NoFocusedWindow {
        pid: i32,
    },
    /// Failed to retrieve children of a window element
    ChildrenAccessFailed {
        pid: i32,
        reason: String,
    },
    /// Accessibility API denied access
    AccessibilityDenied {
        pid: i32,
    },
    /// Operation timed out
    Timeout {
        operation: String,
        duration_ms: u64,
    },
    /// Invalid or corrupted element data
    InvalidElement {
        details: String,
    },
}

impl ExtractionError {
    /// Get the PID associated with this error, if applicable
    pub fn pid(&self) -> Option<i32> {
        match self {
            ExtractionError::InvalidProcess { pid, .. }
            | ExtractionError::NoFocusedWindow { pid }
            | ExtractionError::ChildrenAccessFailed { pid, .. }
            | ExtractionError::AccessibilityDenied { pid } => Some(*pid),
            _ => None,
        }
    }

    /// Check if this error is recoverable (can retry)
    pub fn is_recoverable(&self) -> bool {
        match self {
            ExtractionError::NoFocusedWindow { .. } => true,
            ExtractionError::ChildrenAccessFailed { .. } => true,
            ExtractionError::Timeout { .. } => true,
            ExtractionError::InvalidProcess { .. } => false,
            ExtractionError::AccessibilityDenied { .. } => false,
            ExtractionError::InvalidElement { .. } => false,
        }
    }

    /// Get error severity level
    pub fn severity(&self) -> ErrorSeverity {
        match self {
            ExtractionError::InvalidProcess { .. } => ErrorSeverity::Critical,
            ExtractionError::AccessibilityDenied { .. } => ErrorSeverity::Critical,
            ExtractionError::NoFocusedWindow { .. } => ErrorSeverity::Medium,
            ExtractionError::ChildrenAccessFailed { .. } => ErrorSeverity::Low,
            ExtractionError::Timeout { .. } => ErrorSeverity::High,
            ExtractionError::InvalidElement { .. } => ErrorSeverity::Low,
        }
    }
}

impl fmt::Display for ExtractionError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            ExtractionError::InvalidProcess { pid, reason } => {
                write!(f, "Failed to create AX element for PID {}: {}", pid, reason)
            }
            ExtractionError::NoFocusedWindow { pid } => {
                write!(f, "No focused window found for PID {}", pid)
            }
            ExtractionError::ChildrenAccessFailed { pid, reason } => {
                write!(f, "Failed to get window children for PID {}: {}", pid, reason)
            }
            ExtractionError::AccessibilityDenied { pid } => {
                write!(f, "Accessibility permission denied for PID {}", pid)
            }
            ExtractionError::Timeout { operation, duration_ms } => {
                write!(f, "Operation '{}' timed out after {}ms", operation, duration_ms)
            }
            ExtractionError::InvalidElement { details } => {
                write!(f, "Invalid element data: {}", details)
            }
        }
    }
}

impl std::error::Error for ExtractionError {}

/// Convenience conversion from ExtractionError to String for FFI boundary
impl From<ExtractionError> for String {
    fn from(error: ExtractionError) -> String {
        error.to_string()
    }
}

/// Error severity levels
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum ErrorSeverity {
    Low = 0,
    Medium = 1,
    High = 2,
    Critical = 3,
}

impl fmt::Display for ErrorSeverity {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            ErrorSeverity::Low => write!(f, "LOW"),
            ErrorSeverity::Medium => write!(f, "MEDIUM"),
            ErrorSeverity::High => write!(f, "HIGH"),
            ErrorSeverity::Critical => write!(f, "CRITICAL"),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_error_display() {
        let err = ExtractionError::InvalidProcess {
            pid: 1234,
            reason: "Process not found".to_string(),
        };
        assert_eq!(
            err.to_string(),
            "Failed to create AX element for PID 1234: Process not found"
        );
    }

    #[test]
    fn test_error_pid_extraction() {
        let err = ExtractionError::NoFocusedWindow { pid: 5678 };
        assert_eq!(err.pid(), Some(5678));

        let err = ExtractionError::Timeout {
            operation: "fetch".to_string(),
            duration_ms: 1000,
        };
        assert_eq!(err.pid(), None);
    }

    #[test]
    fn test_error_recoverability() {
        assert!(ExtractionError::NoFocusedWindow { pid: 1 }.is_recoverable());
        assert!(!ExtractionError::InvalidProcess {
            pid: 1,
            reason: "".to_string()
        }
        .is_recoverable());
    }

    #[test]
    fn test_error_severity() {
        assert_eq!(
            ExtractionError::InvalidProcess {
                pid: 1,
                reason: "".to_string()
            }
            .severity(),
            ErrorSeverity::Critical
        );
        assert_eq!(
            ExtractionError::NoFocusedWindow { pid: 1 }.severity(),
            ErrorSeverity::Medium
        );
    }

    #[test]
    fn test_severity_ordering() {
        assert!(ErrorSeverity::Low < ErrorSeverity::Medium);
        assert!(ErrorSeverity::Medium < ErrorSeverity::High);
        assert!(ErrorSeverity::High < ErrorSeverity::Critical);
    }

    #[test]
    fn test_error_to_string_conversion() {
        let err = ExtractionError::NoFocusedWindow { pid: 1234 };
        let s: String = err.into();
        assert_eq!(s, "No focused window found for PID 1234");
    }
}
