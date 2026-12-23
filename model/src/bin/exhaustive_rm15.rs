//! Decodes all 64 RM(1,5) codewords with every pattern of 0 to 7 errors, then all the
//! 8-error patterns to see what happens one step past the guarantee.
//! Nothing is sampled or skipped. Uses 4 threads.
//! Run from model/: cargo run --release --bin exhaustive_rm15

use mars_to_pqc::rm15::*;
use std::{thread, time::Instant};

const THREADS: u8 = 4;

/// (patterns tried per message, decodes, correct decodes)
fn check(errors: u32) -> (u64, u64, u64) {
    // A scope waits for its threads before it ends, like std::jthread in C++.
    let results: Vec<(u64, u64)> = thread::scope(|scope| {
        let workers: Vec<_> = (0..THREADS)
            .map(|t| {
                scope.spawn(move || {
                    let (mut tried, mut correct) = (0, 0);
                    // Each thread takes every 4th message.
                    for message in (t..MESSAGES).step_by(THREADS as usize) {
                        let sent = encode(message);
                        for error in patterns(errors) {
                            tried += 1;
                            correct += (decode(sent ^ error) == message) as u64;
                        }
                    }
                    (tried, correct)
                })
            })
            .collect();
        workers.into_iter().map(|w| w.join().unwrap()).collect()
    });
    let tried: u64 = results.iter().map(|r| r.0).sum();
    let correct = results.iter().map(|r| r.1).sum();
    (tried / MESSAGES as u64, tried, correct)
}

/// n choose k, to confirm the loop really visited every pattern.
fn choose(n: u64, k: u64) -> u64 {
    (0..k).fold(1, |c, i| c * (n - i) / (i + 1))
}

fn main() {
    let start = Instant::now();
    let (mut all_patterns, mut all_tried) = (0, 0);
    println!("errors    patterns      decodes      correct");
    for errors in 0..=ALWAYS_CORRECTS + 1 {
        let (per_message, tried, correct) = check(errors);
        println!("{errors:>6} {per_message:>11} {tried:>12} {correct:>12}");
        assert_eq!(per_message, choose(32, errors as u64), "missed a pattern");
        if errors <= ALWAYS_CORRECTS {
            assert_eq!(
                correct, tried,
                "a word with {errors} errors was not corrected"
            );
            all_patterns += per_message;
            all_tried += tried;
        }
    }
    println!(
        "0-7 errors: {all_patterns} patterns x 64 messages = {all_tried} decodes, all correct"
    );
    println!("took {:.1} s", start.elapsed().as_secs_f64());
}
