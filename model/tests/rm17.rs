//! RM(1,7) with repetition, checked against the official HQC data in tests/hqc/.

use mars_to_pqc::{photo::Random, rm17::*};

fn hex(text: &str) -> Vec<u8> {
    (0..text.len() / 2)
        .map(|i| u8::from_str_radix(&text[2 * i..2 * i + 2], 16).unwrap())
        .collect()
}

/// Splits bytes into 16-byte codewords.
fn words(bytes: &[u8]) -> Vec<u128> {
    bytes
        .as_chunks::<16>()
        .0
        .iter()
        .map(|c| from_bytes(*c))
        .collect()
}

/// Checks one parameter set. Returns how many bit errors the official noisy word had.
fn check_official(file: &str, copies: usize) -> u32 {
    let field = |name: &str| {
        let line = file
            .lines()
            .find(|l| l.split(' ').next() == Some(name))
            .unwrap();
        hex(line.split(' ').nth(1).unwrap())
    };
    let input = field("encoder_in");

    let mut encoded = Vec::new();
    for &byte in &input {
        for _ in 0..copies {
            encoded.extend(to_bytes(encode(byte)));
        }
    }
    assert_eq!(encoded, field("encoder_out"), "encoder");

    let noisy = field("decoder_in");
    let decoded: Vec<u8> = words(&noisy).chunks(copies).map(decode).collect();
    assert_eq!(decoded, field("decoder_out"), "decoder");
    noisy
        .iter()
        .zip(&encoded)
        .map(|(a, b)| (a ^ b).count_ones())
        .sum()
}

#[test]
fn matches_the_official_hqc_1_values() {
    let errors = check_official(include_str!("hqc/hqc-1.txt"), HQC1_COPIES);
    assert!(
        errors > 1000,
        "the decoder input should be noisy, got {errors} errors"
    );
}

#[test]
fn matches_the_official_hqc_3_values() {
    assert!(check_official(include_str!("hqc/hqc-3.txt"), HQC3_COPIES) > 1000);
}

#[test]
fn matches_the_official_hqc_5_values() {
    assert!(check_official(include_str!("hqc/hqc-5.txt"), HQC5_COPIES) > 1000);
}

/// Random words often tie, so this checks the tie rule against the official C code.
#[test]
fn matches_the_reference_code_on_random_words() {
    let files = [
        (include_str!("hqc/hqc-ref-random-1.txt"), HQC1_COPIES),
        (include_str!("hqc/hqc-ref-random-5.txt"), HQC5_COPIES),
    ];
    let (mut checked, mut ties) = (0, 0);
    for (file, copies) in files {
        for line in file.lines() {
            let (word, expected) = line.split_once(' ').unwrap();
            let received = words(&hex(word));
            assert_eq!(received.len(), copies);
            assert_eq!(decode(&received), hex(expected)[0]);

            let all = scores(&received).map(i16::abs);
            let best = *all.iter().max().unwrap();
            ties += (all.iter().filter(|&&s| s == best).count() > 1) as u32;
            checked += 1;
        }
    }
    assert_eq!(checked, 6 * 46 + 6 * 90);
    assert!(ties > 100, "only {ties} ties, too few to test the tie rule");
}

#[test]
fn codewords_are_64_or_128_apart() {
    for a in 0..=255u8 {
        for b in 0..a {
            let distance = (encode(a) ^ encode(b)).count_ones();
            assert_eq!(distance, if a ^ b == 0x80 { 128 } else { 64 });
        }
    }
}

/// Random sample, not every pattern: 128 choose 31 is far too many.
/// One copy corrects any 31 errors, 3 copies any 95, 5 copies any 159.
#[test]
fn corrects_random_errors_up_to_the_guarantee() {
    let mut random = Random::new(7);
    for copies in [1, 3, 5] {
        let guaranteed = (64 * copies - 1) / 2;
        for byte in 0..=255u8 {
            for _ in 0..4 {
                let mut received = vec![encode(byte); copies];
                let mut flipped = 0;
                while flipped < guaranteed {
                    let position = random.next_u64() as usize % (128 * copies);
                    let bit = 1u128 << (position % 128);
                    // Only count a position that was not flipped before.
                    if (received[position / 128] ^ encode(byte)) & bit == 0 {
                        received[position / 128] ^= bit;
                        flipped += 1;
                    }
                }
                assert_eq!(decode(&received), byte);
            }
        }
    }
}
