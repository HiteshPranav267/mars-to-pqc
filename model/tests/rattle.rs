//! The proved Rattle program (formal/rattle) is a separate piece of code. This test links it to the
//! Rust model: both must give the same answer for every input. The file is written by formal/rattle/run.sh.

use mars_to_pqc::{decode, encode};

#[test]
fn proved_program_agrees_with_this_model_on_every_input() {
    let (mut encoded, mut decoded, mut trips) = (0, 0, 0);
    for line in include_str!("../../formal/rattle/results/answers.txt").lines() {
        let mut parts = line.split(' ');
        let kind = parts.next().unwrap();
        let n: Vec<u8> = parts.map(|p| p.parse().unwrap()).collect();
        match kind {
            "encode" => {
                assert_eq!(n[0], encoded, "messages must be in order, none missing");
                assert_eq!(n[1], encode(n[0]), "encode({})", n[0]);
                encoded += 1;
            }
            "decode" => {
                assert_eq!(usize::from(n[0]), decoded, "words must be in order, none missing");
                assert_eq!(n[1], decode(n[0]), "decode({})", n[0]);
                decoded += 1;
            }
            "round_trip" => {
                assert_eq!(n[0], n[2], "message {} with flip {}", n[0], n[1]);
                trips += 1;
            }
            other => panic!("unknown line: {other}"),
        }
    }
    assert_eq!((encoded, decoded, trips), (16, 256, 144));
}
