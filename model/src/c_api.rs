//! Functions the C++ testbench calls, so the hardware is checked against this exact model.
//! Built with: cargo rustc --release --lib --crate-type staticlib

use crate::{hardware, rm15, rm17};

#[unsafe(no_mangle)]
pub extern "C" fn model13_encode(message: u8) -> u8 {
    crate::encode(message)
}

#[unsafe(no_mangle)]
pub extern "C" fn model13_decode(received: u8) -> u8 {
    crate::decode(received)
}

#[unsafe(no_mangle)]
pub extern "C" fn model15_encode(message: u8) -> u32 {
    rm15::encode(message)
}

#[unsafe(no_mangle)]
pub extern "C" fn model15_decode(received: u32) -> u8 {
    rm15::decode(received)
}

/// Writes 4 words of 32 bits. Position i is bit i % 32 of word i / 32.
/// # Safety
/// `out` must point to 4 writable u32 values.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn model17_encode(byte: u8, out: *mut u32) {
    let word = rm17::encode(byte);
    // C++ hands us a raw pointer. Rust cannot check it, so this part is marked unsafe.
    let out = unsafe { std::slice::from_raw_parts_mut(out, 4) };
    for (i, part) in out.iter_mut().enumerate() {
        *part = (word >> (32 * i)) as u32;
    }
}

/// Reads `copies` codewords of 4 words each, in the same layout.
/// # Safety
/// `words` must point to 4 * `copies` readable u32 values.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn model17_decode(words: *const u32, copies: usize) -> u8 {
    let words = unsafe { std::slice::from_raw_parts(words, 4 * copies) };
    let copies: Vec<u128> = words
        .as_chunks::<4>()
        .0
        .iter()
        .map(|w| (0..4).fold(0, |all, i| all | (w[i] as u128) << (32 * i)))
        .collect();
    rm17::decode(&copies)
}

// ---- For steps_tb.cpp: the registers the web page shows ---------------------------

#[unsafe(no_mangle)]
pub extern "C" fn model_butterfly_register(received: u32, done: usize, position: usize) -> i16 {
    hardware::butterfly_registers(received, done)[position]
}

/// Size of the best score so far, 0 if there is none yet.
#[unsafe(no_mangle)]
pub extern "C" fn model_best_size(received: u32, done: usize) -> i16 {
    hardware::best_so_far(received, done).map_or(0, |(size, _)| size)
}

#[unsafe(no_mangle)]
pub extern "C" fn model_best_message(received: u32, done: usize) -> u8 {
    hardware::best_so_far(received, done).map_or(0, |(_, message)| message)
}
