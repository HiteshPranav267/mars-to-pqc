//! RM(1,7) with repetition, the inner code of HQC (specification v5.1, section 3.5.3).
//! One byte becomes a 128-bit codeword, and the codeword is sent 3 or 5 times.
//! This is only one layer of HQC, not the whole key exchange. Educational only.
//!
//! byte: m0 is the top bit (0x80), the low 7 bits are m1..m7
//! word: 128 bits in a u128, position i is `(word >> i) & 1`

use crate::transform::{find_peak, hadamard_in_place};

pub const LENGTH: usize = 128;
const M0: u8 = 0x80;

/// How many times each parameter set repeats a codeword (Table 7 of the specification).
pub const HQC1_COPIES: usize = 3;
pub const HQC3_COPIES: usize = 5;
pub const HQC5_COPIES: usize = 5;

/// bit i = m0 XOR parity(i AND m1..m7)
pub fn encode(byte: u8) -> u128 {
    let m0 = byte >> 7;
    let rest = byte & 0x7f;
    let mut word = 0;
    for i in 0..LENGTH {
        let bit = m0 ^ crate::parity(i as u8 & rest);
        word |= (bit as u128) << i;
    }
    word
}

/// Adds the copies up, then runs the usual transform. With 3 copies each input is -3 to +3
/// instead of -1 or +1, so a position where the copies agree counts for more.
/// `&[u128]` is a slice: a pointer and a length, like std::span in C++.
pub fn scores(copies: &[u128]) -> [i16; LENGTH] {
    let mut values = [0; LENGTH];
    for copy in copies {
        for i in 0..LENGTH {
            values[i] += 1 - 2 * ((copy >> i) & 1) as i16;
        }
    }
    hadamard_in_place(&mut values);
    values
}

pub fn decode(copies: &[u128]) -> u8 {
    let scores = scores(copies);
    let peak = find_peak(&scores);
    // Our signs are the opposite of HQC's (they count a 1 bit as positive), so where the
    // specification says "positive peak sets the top bit", here it is a negative one.
    if scores[peak] < 0 {
        M0 | peak as u8
    } else {
        peak as u8
    }
}

/// HQC stores position 0 in the top bit of the first byte.
pub fn to_bytes(word: u128) -> [u8; 16] {
    word.reverse_bits().to_be_bytes()
}

pub fn from_bytes(bytes: [u8; 16]) -> u128 {
    u128::from_be_bytes(bytes).reverse_bits()
}
