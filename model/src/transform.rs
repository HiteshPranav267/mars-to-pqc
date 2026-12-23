//! The two steps every first-order Reed-Muller decoder shares, for any length N = 2^m.
//! RM(1,3) in lib.rs keeps its own version that remembers every column for the worksheet.
//!
//! `<const N: usize>` is like C++ `template <std::size_t N>`: the compiler makes one copy
//! of the function for each length we use.
#![allow(clippy::needless_range_loop)]

/// Fast Hadamard transform. Overwrites the input with the scores.
pub fn hadamard_in_place<const N: usize>(values: &mut [i16; N]) {
    let mut gap = 1;
    while gap < N {
        for block in (0..N).step_by(2 * gap) {
            for top in block..block + gap {
                let a = values[top];
                let b = values[top + gap];
                values[top] = a + b;
                values[top + gap] = a - b;
            }
        }
        gap *= 2;
    }
}

/// Position of the score furthest from zero. The smallest position wins a tie.
pub fn find_peak<const N: usize>(scores: &[i16; N]) -> usize {
    let mut best = 0;
    for i in 1..N {
        if scores[i].abs() > scores[best].abs() {
            best = i;
        }
    }
    best
}
