# mars-to-pqc

![The same Mars photo sent through 10% noise, with and without the code](docs/photo.png)

One error-correcting code, from the Mariner 9 spacecraft (1971) to HQC, a post-quantum key exchange: a Rust
model, three hardware decoders in SystemVerilog, and web pages that show every step.

## How to run

You need [Rust](https://rustup.rs) and `rustup target add wasm32-unknown-unknown`.

    cd model
    cargo run --bin build_ui    # build the model for the browser

Then open `ui/index.html`. No server needed. The pages are the 8-bit code step by step, the Mariner 9 code, the photo
demo (it takes your own picture too), the three hardware decoders clock by clock, and the code inside HQC.

Tests:

    cargo test                                  # quick tests
    cargo run --release --bin exhaustive_rm15   # 289 million decodes, about 20 seconds
    cargo run --release --bin photo_report      # the photo table below

In Linux or WSL, with [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build):

    tb/run.sh                   # RTL against the Rust model
    tb/run.sh full              # every case in the table below, about 20 minutes
    sby -f formal/rm13.sby      # the proof

## Results

**Photo**, 320 x 182 pixels, wrong pixels after noise ([all rows](docs/results/photo_report.txt)):

| Bits flipped | No code | RM(1,5) | No code, same energy as RM(1,5) |
|---|---|---|---|
| 5% | 26.4% | 0.003% | 0.045% |
| 10% | 46.5% | 0.14% | 0.83% |
| 20% | 73.5% | 9.8% | 14.6% |

The code sends 32 bits for every 6, so the last column is the fair one: the plain picture gets the same total energy.

**Hardware**: area and timing on SKY130 are not measured yet.

## Proved or tested?

**Proved** (SymbiYosys): the RM(1,3) encoder and decoder in SystemVerilog give back every message when at most one bit
flips. The same check fails with two flips, as it should. This is a proof about `rtl/rm_encoder.sv` with M = 3 and
`rtl/rm13_decoder.sv`, not about the Rust code or the larger decoders.

**Not done yet:** a Rattle proof of the Rust RM(1,3) code. It is waiting for a Rattle compiler, which needs about 32 GB
of memory to build. Version to use: [anthropics/rattle](https://github.com/anthropics/rattle), commit
3237c1496bb7566637d2bacf51c67d8c984d4e56.

**Exhaustively tested** (every case was run):

| What | Cases |
|---|---|
| Rust RM(1,3) | 16 messages with every pattern of 0 to 3 errors |
| Rust RM(1,5) | 64 messages with every pattern of 0 to 7 errors: 288,951,872 words, all correct |
| RTL encoders | every message, for 8, 32 and 128 bits |
| RTL `rm13_decoder` against Rust | all 256 words |
| RTL parallel RM(1,5) decoder against Rust | all 4,294,967,296 possible received words |
| RTL correlator and one-butterfly RM(1,5) decoders against Rust | 64 messages with every pattern of 0 to 7 errors, 288,951,872 words each |

**Randomly tested:** the RTL decoders with gaps and resets, the HQC-sized decoders (5,000 words each), and RM(1,7) in Rust
with as many errors as it is guaranteed to fix.

**Checked against official data:** RM(1,7) with 3 and 5 copies matches the encoder and decoder values published for
HQC-1, HQC-3 and HQC-5, and the official C code on 816 random words. The HQC-1 values also pass through the RTL.

## What I learned

Notes with worked examples and questions: [docs/notes.md](docs/notes.md).

- A fast algorithm does not always give a small circuit. The fast transform with one butterfly needs far more hardware
  than simply comparing with one pattern per clock, and it is slower.
- "The code wins" depends on what you compare. At 10% noise it looks 340 times better, or 6 times with equal energy.
- Many lectures say Mariner 9 sent one 6-bit pixel per codeword. NASA's own guide says its pixels had 9 bits.

## Known limits

- Educational only. This is one layer of HQC, with no Reed-Solomon code, no cryptography and no protection against timing attacks.
- The decoders settle each bit as 0 or 1 first. Real receivers do better by keeping the signal strength.
- Beyond the guaranteed number of errors the decoder still answers and does not say it is unsure.

## Sources

HQC specification v5.1 and test data, JPL Technical Report 32-1526 Vol. IV and JPL TM 33-723: links in the
[notes](docs/notes.md). Photo: NASA/JPL-Caltech, [PIA15090](photo/SOURCE.md).
