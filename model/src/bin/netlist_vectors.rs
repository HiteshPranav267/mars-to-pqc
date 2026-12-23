//! Prints test words for tb/netlist_tb.sv: the received word and the right answer, in hex.
//! Half are codewords with 0 to 7 errors, half are random words.
//! Run from model/: cargo run --release --bin netlist_vectors > vectors.txt

use mars_to_pqc::{photo::Random, rm15};

fn main() {
    let mut random = Random::new(1971);
    for n in 0..2000 {
        let mut word = random.next_u64() as u32;
        if n % 2 == 0 {
            word = rm15::encode(n as u8 / 2 % rm15::MESSAGES);
            for _ in 0..n / 2 % 8 {
                word ^= 1 << (random.next_u64() % 32);
            }
        }
        println!("{word:08x} {:02x}", rm15::decode(word));
    }
}
