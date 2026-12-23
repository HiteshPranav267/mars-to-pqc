//! Prints how many pixels come out wrong at several noise levels.
//! Run from model/: cargo run --release --bin photo_report

use mars_to_pqc::photo::*;

const SEED: u64 = 1971;

fn main() {
    let photo = read_pgm(&std::fs::read("../photo/nirgal-vallis.pgm").unwrap());
    let total = photo.pixels.len();
    println!(
        "{} x {} = {total} pixels, seed {SEED}. Wrong pixels, in percent:",
        photo.width, photo.height
    );
    println!(
        "bits flipped   no code   5 copies   RM(1,5)   no code, same energy (its bit error rate)"
    );
    for percent in [1, 2, 5, 8, 10, 12, 15, 20, 25] {
        let rate = percent as f64 / 100.0;
        let wrong = |scheme, rate| {
            let output = transmit(&photo.pixels, scheme, rate, SEED);
            100.0 * wrong_pixels(&photo.pixels, &output) as f64 / total as f64
        };
        let equal = plain_rate_with_equal_energy(rate);
        println!(
            "{percent:>11}% {:>9.3} {:>10.3} {:>9.3} {:>10.3} ({:.4}%)",
            wrong(Scheme::Plain, rate),
            wrong(Scheme::Repeat5, rate),
            wrong(Scheme::ReedMuller, rate),
            wrong(Scheme::Plain, equal),
            100.0 * equal,
        );
    }
}
