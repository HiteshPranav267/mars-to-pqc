//! RM(1,3) is tiny (16 messages, 256 possible received words), so these tests try
//! every case instead of picking random ones.

#![allow(clippy::needless_range_loop)]

use mars_to_pqc::*;

/// Every way to flip exactly `count` of the 8 bits. A 1 in the pattern means "flip".
fn error_patterns(count: u32) -> Vec<u8> {
    // Vec is Rust's std::vector. filter keeps items, collect puts them in the Vec.
    (0..=255u8).filter(|e| e.count_ones() == count).collect()
}

/// Reads a word written with position 0 on the left, as in the notes.
fn word(text: &str) -> u8 {
    let mut w = 0;
    for (i, c) in text.chars().enumerate() {
        if c == '1' {
            w |= 1 << i;
        }
    }
    w
}

#[test]
fn matches_the_examples_worked_by_hand() {
    assert_eq!(encode(0b1011), word("10011001"));

    let received = word("10111001"); // position 2 flipped
    let columns = hadamard_columns(to_signs(received));
    assert_eq!(columns[0], [-1, 1, -1, -1, -1, 1, 1, -1]);
    assert_eq!(columns[1], [0, -2, -2, 0, 0, -2, 0, 2]);
    assert_eq!(columns[2], [-2, -2, 2, -2, 0, 0, 0, -4]);
    assert_eq!(columns[3], [-2, -2, 2, -6, -2, -2, 2, 2]);
    assert_eq!(decode(received), 0b1011);
}

/// Second way to encode: XOR together the generator matrix rows picked by the message.
/// The rows are the RM(1,3)-sized version of the pattern in the HQC spec, section 3.5.3.
#[test]
fn encoder_agrees_with_generator_matrix() {
    let rows = [
        word("11111111"),
        word("00001111"),
        word("00110011"),
        word("01010101"),
    ];
    for message in 0..MESSAGES {
        let mut expected = 0;
        for (r, row) in rows.iter().enumerate() {
            if (message >> (3 - r)) & 1 == 1 {
                expected ^= row;
            }
        }
        assert_eq!(encode(message), expected, "message {message:04b}");
    }
}

#[test]
fn minimum_distance_is_4() {
    let mut smallest = u32::MAX;
    for a in 0..MESSAGES {
        for b in 0..a {
            smallest = smallest.min(distance(encode(a), encode(b)));
        }
    }
    assert_eq!(smallest, 4);
}

/// The fast version must equal the definition: entry j = sum of x[i] * (-1)^parity(i AND j).
#[test]
fn fast_transform_equals_the_definition_for_all_256_words() {
    for received in 0..=255u8 {
        let x = to_signs(received);
        let fast = hadamard(x);
        for j in 0..LENGTH {
            let mut slow = 0;
            for i in 0..LENGTH {
                slow += if parity((i & j) as u8) == 0 {
                    x[i]
                } else {
                    -x[i]
                };
            }
            assert_eq!(fast[j], slow, "word {received:08b}, entry {j}");
        }
    }
}

#[test]
fn corrects_every_0_and_1_bit_error() {
    let mut cases = 0;
    for message in 0..MESSAGES {
        for count in 0..=1 {
            for error in error_patterns(count) {
                let received = encode(message) ^ error;
                assert_eq!(decode(received), message);
                assert_eq!(
                    tied_positions(received).count_ones(),
                    1,
                    "should be a clear winner"
                );
                cases += 1;
            }
        }
    }
    assert_eq!(cases, 16 * (1 + 8));
}

/// Two errors are beyond what the code can fix. This records exactly what happens:
/// four entries always tie, the true message is one of them, and the guess is right
/// 1 time in 4.
#[test]
fn two_errors_always_give_a_four_way_tie() {
    let mut cases = 0;
    let mut lucky = 0;
    for message in 0..MESSAGES {
        for error in error_patterns(2) {
            let received = encode(message) ^ error;
            let entries = hadamard(to_signs(received));
            let tied = tied_positions(received);
            assert_eq!(tied.count_ones(), 4);

            let truth_is_tied = (0..LENGTH)
                .any(|i| (tied >> i) & 1 == 1 && message_for_entry(i, entries[i]) == message);
            assert!(truth_is_tied);

            cases += 1;
            if decode(received) == message {
                lucky += 1;
            }
        }
    }
    assert_eq!((cases, lucky), (448, 112));
}

/// Worse than a tie: 3 errors land 1 step from a different codeword, so the decoder
/// "corrects" to the wrong message with a clear winner and no warning.
#[test]
fn three_errors_always_decode_to_the_wrong_message() {
    for message in 0..MESSAGES {
        for error in error_patterns(3) {
            let received = encode(message) ^ error;
            assert_ne!(decode(received), message);
            assert_eq!(tied_positions(received).count_ones(), 1);
        }
    }
}

#[test]
fn ties_go_to_the_smallest_position() {
    for received in 0..=255u8 {
        let peak = find_peak(hadamard(to_signs(received)));
        assert_eq!(peak as u32, tied_positions(received).trailing_zeros());
    }
}
