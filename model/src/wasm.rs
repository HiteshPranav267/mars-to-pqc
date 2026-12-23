//! Functions the web page can call. Only plain numbers cross the boundary, so each
//! function returns one number and the page calls it once per value it wants to show.
//! `extern "C"` and `no_mangle` do the same job as `extern "C"` in C++: the function
//! keeps its plain name, so JavaScript can find it.

use crate::*;

#[unsafe(no_mangle)]
pub extern "C" fn ui_parity(x: u8) -> u8 {
    parity(x)
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_encode(message: u8) -> u8 {
    encode(message)
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_decode(received: u8) -> u8 {
    decode(received)
}

/// One number from the transform. Column 0 is the input, column 3 the result.
#[unsafe(no_mangle)]
pub extern "C" fn ui_value(received: u8, column: usize, position: usize) -> i32 {
    hadamard_columns(to_signs(received))[column][position]
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_pair_top(stage: usize, k: usize) -> usize {
    butterfly_pair(stage, k).0
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_pair_bottom(stage: usize, k: usize) -> usize {
    butterfly_pair(stage, k).1
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_peak(received: u8) -> usize {
    find_peak(hadamard(to_signs(received)))
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_tied(received: u8) -> u8 {
    tied_positions(received)
}

/// The message that one entry of the result stands for.
#[unsafe(no_mangle)]
pub extern "C" fn ui_message_for_entry(received: u8, position: usize) -> u8 {
    message_for_entry(position, hadamard(to_signs(received))[position])
}

#[unsafe(no_mangle)]
pub extern "C" fn ui_distance(a: u8, b: u8) -> u32 {
    distance(a, b)
}
