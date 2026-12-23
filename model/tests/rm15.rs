//! Quick RM(1,5) tests. The full 0-7 error check is `--bin exhaustive_rm15`.
#![allow(clippy::needless_range_loop)]

use mars_to_pqc::{parity, rm15::*};

#[test]
fn matches_the_example_worked_by_hand() {
    // m0 = 1, m1..m5 = 00011: the RM(1,3) word 10011001 written four times.
    assert_eq!(encode(0b100011), u32::from_le_bytes([0b10011001; 4]));
    // 7 errors in the first 7 positions: score 32 - 2 * 7 = 18, negative because m0 = 1.
    let received = encode(0b100011) ^ 0b1111111;
    assert_eq!(scores(received)[0b00011], -18);
    assert_eq!(decode(received), 0b100011);
}

#[test]
fn codewords_are_16_or_32_apart() {
    for a in 0..MESSAGES {
        for b in 0..a {
            let distance = (encode(a) ^ encode(b)).count_ones();
            // Only a word and its full inverse (same m1..m5) are 32 apart.
            assert_eq!(distance, if a ^ b == 0b100000 { 32 } else { 16 });
        }
    }
}

#[test]
fn corrects_every_pattern_of_0_to_3_errors() {
    for message in 0..MESSAGES {
        for errors in 0..=3 {
            for error in patterns(errors) {
                assert_eq!(decode(encode(message) ^ error), message);
            }
        }
    }
}

#[test]
fn fast_scores_equal_the_definition() {
    // 1000 words from a simple repeatable generator.
    let mut word = 1u32;
    for _ in 0..1000 {
        word = word.wrapping_mul(1664525).wrapping_add(1013904223);
        let fast = scores(word);
        for j in 0..LENGTH {
            let mut slow = 0;
            for i in 0..LENGTH {
                let differs = ((word >> i) & 1) as u8 ^ parity((i & j) as u8);
                slow += 1 - 2 * differs as i16;
            }
            assert_eq!(fast[j], slow);
        }
    }
}

/// Codewords 000000 and 010000 differ in positions 16-31. Flip half of those and the
/// word is 8 away from both.
#[test]
fn eight_errors_can_tie() {
    let received = encode(0b010000) ^ 0x00ff_0000;
    let all = scores(received);
    let best = all.iter().map(|s| s.abs()).max().unwrap();
    assert_eq!(best, 16);
    assert!(all.iter().filter(|s| s.abs() == best).count() > 1);
    assert_ne!(decode(received), 0b010000);
}
