//! RM(1,5), the Mariner 9 code: 6 message bits sent as 32 bits, any 7 errors fixed.
//! Same rules as RM(1,3) in lib.rs, only longer.
//!
//! message: 0-63 written m0 m1 m2 m3 m4 m5, m0 is the top bit (value 32)
//! word:    32 bits in a u32, position i is `(word >> i) & 1`

use crate::transform::{find_peak, hadamard_in_place};

pub const LENGTH: usize = 32;
pub const MESSAGES: u8 = 64;
/// 7 errors or fewer are always corrected: (minimum distance 16 - 1) / 2, rounded down.
pub const ALWAYS_CORRECTS: u32 = 7;
const M0: u8 = 0b100000;

/// bit i = m0 XOR parity(i AND m1..m5)
pub fn encode(message: u8) -> u32 {
    let m0 = (message >> 5) & 1;
    let rest = message & 0b011111;
    let mut word = 0;
    for i in 0..LENGTH {
        let bit = m0 ^ crate::parity(i as u8 & rest);
        word |= (bit as u32) << i;
    }
    word
}

/// All 32 scores: agreements minus disagreements with each pattern.
pub fn scores(received: u32) -> [i16; LENGTH] {
    // 0 becomes +1 and 1 becomes -1, without a branch: 1 - 2 * bit.
    let mut values = std::array::from_fn(|i| 1 - 2 * ((received >> i) & 1) as i16);
    hadamard_in_place(&mut values);
    values
}

/// The message a score stands for: position gives m1..m5, a negative sign means m0 = 1.
pub fn message_for_score(position: usize, score: i16) -> u8 {
    let rest = position as u8;
    if score < 0 { M0 | rest } else { rest }
}

pub fn decode(received: u32) -> u8 {
    let scores = scores(received);
    let peak = find_peak(&scores);
    message_for_score(peak, scores[peak])
}

/// The next larger number with the same count of 1 bits (Gosper's method), so starting
/// from `0b111` and repeating visits every way to choose 3 positions out of 32.
/// Returns None after the last one.
pub fn next_pattern(pattern: u32) -> Option<u32> {
    if pattern == 0 {
        return None; // there is only one way to choose nothing
    }
    let lowest = pattern.isolate_lowest_one(); // 0b1100 gives 0b0100
    // checked_add gives None if the sum does not fit in 32 bits. `?` passes that on.
    let carried = pattern.checked_add(lowest)?;
    Some(carried | (((pattern ^ carried) >> 2) / lowest))
}

/// Every pattern with exactly `count` ones, smallest first.
pub fn patterns(count: u32) -> impl Iterator<Item = u32> {
    let first = ((1u64 << count) - 1) as u32;
    std::iter::successors(Some(first), |&p| next_pattern(p))
}
