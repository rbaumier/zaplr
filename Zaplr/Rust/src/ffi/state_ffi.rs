use std::ffi::{CStr, CString, c_char};
use std::ptr;
use std::fs::OpenOptions;
use std::io::Write;
use crate::state::{State, Action, StateDiff, Element as RustElement};

fn rust_log(_msg: &str) {
    // DISABLED: format!() macro allocations cause crashes
    // Same issue as Swift debugLog during strdup
    /*
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open("/tmp/zaplr-rust-debug.log")
    {
        let timestamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_secs();
        let _ = writeln!(file, "[{}] {}", timestamp, msg);
    }
    */
}

#[repr(C)]
pub struct StatePtr(*mut State);

unsafe impl Send for StatePtr {}
unsafe impl Sync for StatePtr {}

#[repr(C)]
pub struct ElementFFI {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
    pub title: *const c_char,
    pub label: *const c_char,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct StateDiffFFI {
    pub tag: u8,  // 0 = FullRender, 1 = UpdateSelection, 2 = Hide
    pub old_index: usize,
    pub new_index: usize,
}

impl From<StateDiff> for StateDiffFFI {
    fn from(diff: StateDiff) -> Self {
        match diff {
            StateDiff::FullRender => StateDiffFFI {
                tag: 0,
                old_index: 0,
                new_index: 0,
            },
            StateDiff::UpdateSelection { old_index, new_index } => StateDiffFFI {
                tag: 1,
                old_index,
                new_index,
            },
            StateDiff::Hide => StateDiffFFI {
                tag: 2,
                old_index: 0,
                new_index: 0,
            },
        }
    }
}

#[no_mangle]
pub extern "C" fn state_create() -> StatePtr {
    let state = Box::new(State::new());
    StatePtr(Box::into_raw(state))
}

#[no_mangle]
pub extern "C" fn state_destroy(state: StatePtr) {
    if !state.0.is_null() {
        unsafe {
            let _ = Box::from_raw(state.0);
        }
    }
}

#[no_mangle]
pub extern "C" fn state_dispatch_show(
    state: StatePtr,
    elements: *const ElementFFI,
    elements_count: usize,
    selected_index: usize,
    shortcut_start_index: usize,
    out_diff: *mut StateDiffFFI,  // OUT PARAMETER instead of return value
) {
    if state.0.is_null() || elements.is_null() || out_diff.is_null() {
        if !out_diff.is_null() {
            unsafe {
                *out_diff = StateDiffFFI { tag: 2, old_index: 0, new_index: 0 };  // Hide
            }
        }
        return;
    }

    unsafe {
        let state_ref = &mut *state.0;

        // Convert FFI elements to Rust elements
        let elements_slice = std::slice::from_raw_parts(elements, elements_count);
        let rust_elements: Vec<RustElement> = elements_slice
            .iter()
            .map(|e| {
                let title = CStr::from_ptr(e.title).to_string_lossy().into_owned();
                let label = CStr::from_ptr(e.label).to_string_lossy().into_owned();

                RustElement {
                    x: e.x,
                    y: e.y,
                    width: e.width,
                    height: e.height,
                    title,
                    label,
                }
            })
            .collect();

        let diff = state_ref.dispatch(Action::Show {
            elements: rust_elements,
            selected_index,
            shortcut_start_index,
        });

        *out_diff = diff.into();
    }
}

#[no_mangle]
pub extern "C" fn state_dispatch_select_index(
    state: StatePtr,
    index: usize,
    out_diff: *mut StateDiffFFI,  // OUT PARAMETER
) {
    // NO format!() - allocations corrupt FFI parameters

    if state.0.is_null() || out_diff.is_null() {
        if !out_diff.is_null() {
            unsafe {
                *out_diff = StateDiffFFI { tag: 2, old_index: 0, new_index: 0 };  // Hide
            }
        }
        return;
    }

    unsafe {
        let state_ref = &mut *state.0;
        let diff = state_ref.dispatch(Action::SelectIndex(index));
        *out_diff = diff.into();
    }
}

#[no_mangle]
pub extern "C" fn state_dispatch_hide(state: StatePtr, out_diff: *mut StateDiffFFI) {
    if state.0.is_null() || out_diff.is_null() {
        if !out_diff.is_null() {
            unsafe {
                *out_diff = StateDiffFFI { tag: 2, old_index: 0, new_index: 0 };
            }
        }
        return;
    }

    unsafe {
        let state_ref = &mut *state.0;
        let diff = state_ref.dispatch(Action::Hide);
        *out_diff = diff.into();
    }
}

#[no_mangle]
pub extern "C" fn state_get_selected_index(state: StatePtr) -> usize {
    if state.0.is_null() {
        return 0;
    }
    unsafe {
        let state_ref = &*state.0;
        state_ref.selected_index()
    }
}

#[no_mangle]
pub extern "C" fn state_get_shortcut_start_index(state: StatePtr) -> usize {
    if state.0.is_null() {
        return 0;
    }
    unsafe {
        let state_ref = &*state.0;
        state_ref.shortcut_start_index()
    }
}

#[no_mangle]
pub extern "C" fn state_get_elements_count(state: StatePtr) -> usize {
    if state.0.is_null() {
        return 0;
    }
    unsafe {
        let state_ref = &*state.0;
        state_ref.elements().len()
    }
}
