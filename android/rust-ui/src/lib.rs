//! Minimal ARM64 Rust UI core used by Moon Launcher.
//!
//! The Android layer owns Activity lifecycle, native View objects and input.
//! Rust owns the shared toolbar layout calculation. Additional screen rendering
//! and UI state will migrate here screen-by-screen after Android API parity tests.

use core::ffi::c_void;

/// JNI bridge called by LauncherActivity to calculate the right-alignment delta.
#[no_mangle]
pub extern "system" fn Java_net_kdt_pojavlaunch_LauncherActivity_moonRustToolbarOffset(
    _env: *mut c_void,
    _class: *mut c_void,
    target_right: f32,
    current_right: f32,
) -> f32 {
    if target_right.is_finite() && current_right.is_finite() {
        target_right - current_right
    } else {
        0.0
    }
}
