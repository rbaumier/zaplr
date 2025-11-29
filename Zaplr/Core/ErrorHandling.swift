import Foundation

// MARK: - Error Handling Guidelines
//
// Zaplr uses Result<T, AccessibilityError> as the primary error handling pattern.
//
// ## Guidelines
//
// 1. All public extraction methods return Result<T, AccessibilityError>
// 2. Internal helper methods may use optional returns (nil on failure)
// 3. Avoid throwing functions - convert to Result at API boundary
// 4. Log errors at the point of occurrence, not at caller
// 5. Use AXSafeCast for all AXUIElement/AXValue casts (never force unwrap)
//
// ## Example
//
//   func extractSomething() -> Result<Something, AccessibilityError> {
//       guard condition else {
//           debugLog("❌ extractSomething: condition failed")
//           return .failure(.invalidElement(reason: "condition failed"))
//       }
//       return .success(something)
//   }
//
// ## Error Types
//
// - AccessibilityError.permissionDenied: User hasn't granted accessibility permissions
// - AccessibilityError.noFocusedApp: No focused application found
// - AccessibilityError.extractionTimeout: Extraction took too long
// - AccessibilityError.invalidElement(reason:): Element is invalid or can't be accessed
// - AccessibilityError.attributeAccessFailed(attribute:element:): Couldn't read attribute
// - AccessibilityError.systemError(underlying:): Wrapped system error
// - AccessibilityError.memoryPressure(availableMemory:): Low memory condition
//
// ## Pattern for Callers
//
//   switch accessibilityExtractor.extractElements(...) {
//   case .success(let result):
//       // Use result.elements
//   case .failure(let error):
//       // Handle error appropriately
//       debugLog("Failed: \(error.localizedDescription)")
//   }

// MARK: - Result Extensions

extension Result where Failure == AccessibilityError {
    /// Log failure and return self (for chaining)
    func logFailure(context: String = "") -> Self {
        if case .failure(let error) = self {
            debugLog("❌ \(context): \(error.localizedDescription)")
        }
        return self
    }

    /// Convert optional success to Result
    static func fromOptional(_ value: Success?, or error: AccessibilityError) -> Self {
        if let value = value {
            return .success(value)
        }
        return .failure(error)
    }
}

// MARK: - AccessibilityError already has localizedDescription in AccessibilityExtractor.swift
// No additional extension needed.
