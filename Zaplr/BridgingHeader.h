//
//  BridgingHeader.h
//  Zaplr
//
//  Swift-Rust bridge header
//

#ifndef BridgingHeader_h
#define BridgingHeader_h

#include "Generated/SwiftBridgeCore.h"
#include "Generated/zaplr/zaplr.h"
#include <CoreServices/CoreServices.h>

/// HIToolbox exports it, but the SDK headers no longer declare it.
/// The array holds the System Settings keyboard shortcuts as dictionaries (kHISymbolicHotKey{Code,Modifiers,Enabled}).
extern OSStatus CopySymbolicHotKeys(CFArrayRef *outHotKeyArray);

#endif /* BridgingHeader_h */
