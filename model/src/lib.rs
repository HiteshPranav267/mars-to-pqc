//! Reed-Muller codes. This file is RM(1,3): 4 message bits sent as 8, 1 flipped bit fixed.
//! rm15.rs is the Mariner 9 code. photo.rs sends pictures with it.
//! rm17.rs is the inner code of HQC.
//! The maths is worked by hand in docs/notes.md. Read that first.
//!
//! Bit layout (matches how HQC lays out its bigger RM(1,7) code):
//!   message: a number 0-15 written m0 m1 m2 m3, so m0 is the top bit (value 8)
//!   word:    8 bits in a u8, where position i is `(word >> i) & 1`

// Loops use plain indices on purpose: positions are what the maths is about.
#![allow(clippy::needless_range_loop)]

#[cfg(not(target_arch = "wasm32"))]
pub mod c_api;
pub mod hardware;
pub mod photo;
pub mod rm15;
pub mod rm17;
pub mod transform;
pub mod wasm;

/// Number of bits in a codeword.
pub const LENGTH: usize = 8;
/// Number of different messages (4 bits).
pub const MESSAGES: u8 = 16;
/// The transform has 3 stages because 8 = 2^3.
pub const STAGES: usize = 3;
/// m0 sits in the top bit of the message. m1 m2 m3 are the three bits below it.
const M0: u8 = 0b1000;

/// 1 if `x` has an odd number of 1 bits, otherwise 0. Same as `^x` in SystemVerilog.
pub fn parity(x: u8) -> u8 {
    (x.count_ones() % 2) as u8
}

/// Encoding rule: bit i = m0 XOR parity(i AND m1m2m3).
pub fn encode(message: u8) -> u8 {
    let m0 = (message >> 3) & 1;
    let rest = message & 0b0111;

    // `mut` is needed because Rust variables are constant by default (C++ is the opposite).
    let mut word = 0;
    // `0..LENGTH` counts 0 to 7, like `for (int i = 0; i < 8; i++)`.
    for i in 0..LENGTH {
        let bit = m0 ^ parity(i as u8 & rest);
        word |= bit << i;
    }
    word // no semicolon: the last expression is the return value
}

/// Turns bits into signs: 0 becomes +1 and 1 becomes -1.
pub fn to_signs(word: u8) -> [i32; LENGTH] {
    // `|i| ...` is a closure, like the C++ lambda `[&](int i) { return ...; }`.
    std::array::from_fn(|i| if (word >> i) & 1 == 0 { 1 } else { -1 })
}

/// The two positions joined by butterfly `k` (0-3) of `stage` (0-2).
/// They are 1 apart in stage 0, 2 apart in stage 1 and 4 apart in stage 2.
pub fn butterfly_pair(stage: usize, k: usize) -> (usize, usize) {
    let gap = 1 << stage;
    let block = k / gap; // each block covers 2 * gap positions
    let top = block * 2 * gap + k % gap;
    (top, top + gap)
}

/// Fast Hadamard transform, keeping every intermediate column.
/// Column 0 is the input and column 3 is the result.
pub fn hadamard_columns(input: [i32; LENGTH]) -> [[i32; LENGTH]; STAGES + 1] {
    let mut columns = [input; STAGES + 1];
    for stage in 0..STAGES {
        for k in 0..LENGTH / 2 {
            let (top, bottom) = butterfly_pair(stage, k);
            let a = columns[stage][top];
            let b = columns[stage][bottom];
            columns[stage + 1][top] = a + b;
            columns[stage + 1][bottom] = a - b;
        }
    }
    columns
}

/// Just the result column.
pub fn hadamard(input: [i32; LENGTH]) -> [i32; LENGTH] {
    hadamard_columns(input)[STAGES]
}

/// Position of the entry furthest from zero.
/// Tie rule: the smallest position wins, because `>` ignores later equal entries.
pub fn find_peak(entries: [i32; LENGTH]) -> usize {
    let mut best = 0;
    for i in 1..LENGTH {
        if entries[i].abs() > entries[best].abs() {
            best = i;
        }
    }
    best
}

/// The message an entry stands for: its position gives m1 m2 m3, its sign gives m0.
pub fn message_for_entry(position: usize, value: i32) -> u8 {
    let rest = position as u8;
    if value < 0 { M0 | rest } else { rest }
}

/// Decodes a received word. It always returns an answer, even when it had to guess.
pub fn decode(received: u8) -> u8 {
    let entries = hadamard(to_signs(received));
    let peak = find_peak(entries);
    message_for_entry(peak, entries[peak])
}

/// Marks every position whose entry is as large as the peak (bit i set = position i ties).
/// Exactly one bit set means the decoder had a clear winner.
pub fn tied_positions(received: u8) -> u8 {
    let entries = hadamard(to_signs(received));
    let largest = entries[find_peak(entries)].abs();
    let mut mask = 0;
    for i in 0..LENGTH {
        if entries[i].abs() == largest {
            mask |= 1 << i;
        }
    }
    mask
}

/// Hamming distance: how many positions differ.
pub fn distance(a: u8, b: u8) -> u32 {
    (a ^ b).count_ones()
}
