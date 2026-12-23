use mars_to_pqc::photo::*;

#[test]
fn without_noise_every_scheme_returns_the_picture() {
    let pixels: Vec<u8> = (0..64).collect();
    for scheme in [Scheme::Plain, Scheme::Repeat5, Scheme::ReedMuller] {
        assert_eq!(transmit(&pixels, scheme, 0.0, 1), pixels);
    }
}

#[test]
fn same_seed_gives_the_same_noise() {
    let pixels = vec![21; 1000];
    let run = |seed| transmit(&pixels, Scheme::Plain, 0.1, seed);
    assert_eq!(run(7), run(7));
    assert_ne!(run(7), run(8));
}

/// First outputs for seed 1234567, from the SplitMix64 test in the Rosetta Code task.
#[test]
fn random_numbers_match_a_published_example() {
    let mut random = Random::new(1234567);
    assert_eq!(random.next_u64(), 6457827717110365317);
    assert_eq!(random.next_u64(), 3203168211198807973);
}

#[test]
fn flips_about_the_right_number_of_bits() {
    let mut random = Random::new(3);
    let flips = (0..100_000).filter(|_| random.chance(0.1)).count();
    // 10,000 expected. 5 standard deviations is about 474.
    assert!((9_526..=10_474).contains(&flips), "{flips}");
}

/// Table values of the normal distribution: Q(0) = 0.5, Q(1.6449) = 5%, Q(3) = 0.13499%.
#[test]
fn q_matches_the_normal_table() {
    assert!((q(0.0) - 0.5).abs() < 1e-9);
    assert!((q(1.644854) - 0.05).abs() < 1e-6);
    assert!((q(3.0) - 0.001349898).abs() < 1e-8);
    assert!((q_inverse(0.05) - 1.644854).abs() < 1e-5);
}

#[test]
fn reads_the_photo() {
    let photo = read_pgm(include_bytes!("../../photo/nirgal-vallis.pgm"));
    assert_eq!((photo.width, photo.height), (320, 182));
    assert!(photo.pixels.iter().all(|&p| p < 64));
}

#[test]
fn colours_become_64_grey_levels() {
    let rgba = [0, 0, 0, 255, 255, 255, 255, 255, 0, 255, 0, 255];
    assert_eq!(grey_from_rgba(&rgba), [0, 63, 37]); // 587 * 255 / 1000 = 149, 149 / 4 = 37
}
