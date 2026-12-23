//! What is inside the two small RM(1,5) decoders of rtl/ after each clock, for the web page.
//! tb/steps_tb.cpp checks these against the registers of the real RTL, clock by clock.

use crate::rm15::{LENGTH, message_for_score, scores};

pub const BUTTERFLIES: usize = 80; // 5 stages of 16

/// The two positions used by butterfly number `n` (0-79), counting through the stages.
pub fn butterfly_positions(n: usize) -> (usize, usize) {
    let (stage, k) = (n / 16, n % 16);
    let gap = 1 << stage;
    let top = k / gap * 2 * gap + k % gap;
    (top, top + gap)
}

/// The 32 registers of rm_decoder_butterfly after `done` butterflies.
pub fn butterfly_registers(received: u32, done: usize) -> [i16; LENGTH] {
    let mut values = std::array::from_fn(|i| 1 - 2 * ((received >> i) & 1) as i16);
    for n in 0..done.min(BUTTERFLIES) {
        let (top, bottom) = butterfly_positions(n);
        let (a, b) = (values[top], values[bottom]);
        values[top] = a + b;
        values[bottom] = a - b;
    }
    values
}

/// Best (size, message) after looking at the first `done` scores. None before the first one.
pub fn best_so_far(received: u32, done: usize) -> Option<(i16, u8)> {
    let mut best = None;
    let mut best_size = 0;
    for (position, score) in scores(received).into_iter().enumerate().take(done) {
        if score.abs() > best_size {
            best_size = score.abs();
            best = Some((best_size, message_for_score(position, score)));
        }
    }
    best
}
