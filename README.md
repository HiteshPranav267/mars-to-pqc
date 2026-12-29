# mars-to-pqc

![The first page: a photo from Mars, without the code on the left of the yellow line and with it on the right](docs/manual/figures/console.png)

One error-correcting code, from the Mariner 9 spacecraft (1971) to HQC, a post-quantum key exchange: a Rust
model, three hardware decoders in SystemVerilog, and pages where you receive a photo from Mars, damage it and repair it.

## How to use it

**Live page: [hiteshpranav267.github.io/mars-to-pqc](https://hiteshpranav267.github.io/mars-to-pqc/)**. Nothing to install, and it works on a phone.

1. Press **Receive the photo**. It arrives full of static.
2. Set the repair code to **On** and watch it clear up. Turn up the static to find where even the code gives up.
3. Set it to **Half** and drag the yellow line to compare both versions of the photo.
4. **Scratch** the photo, or choose **Look closer** and tap a dot to see the bits it travelled as.

The first page guides you through these steps. The other pages go deeper:

| Page | What you do there |
|---|---|
| [The photo](https://hiteshpranav267.github.io/mars-to-pqc/) | Receive it, switch the code on, rub damage into it, tap one dot to see its bits. Your own picture works too |
| [One dot](https://hiteshpranav267.github.io/mars-to-pqc/mariner.html) | Flip any of the 32 bits and see when the decoder gives up |
| [Eight bits](https://hiteshpranav267.github.io/mars-to-pqc/bits.html) | Follow the small code by hand, one butterfly at a time |
| [A fair test](https://hiteshpranav267.github.io/mars-to-pqc/photo.html) | Bet on the code against a plain photo sent with the same energy |
| [On a chip](https://hiteshpranav267.github.io/mars-to-pqc/hardware.html) | Race the three hardware decoders, clock by clock |
| [Quantum-safe keys](https://hiteshpranav267.github.io/mars-to-pqc/hqc.html) | The code inside HQC, with its official test data |

<a href="docs/Mars_to_PQC_Manual.pdf"><img src="docs/manual/cover.png" width="360" alt="Cover of the manual: Mars, half received"></a>

**[Read the manual](docs/Mars_to_PQC_Manual.pdf)** (PDF, 28 pages): how the code works, the pages step by step, the Rust, and what is proved.

## Run it yourself

You need [Rust](https://rustup.rs) and `rustup target add wasm32-unknown-unknown`.

    cd model
    cargo run --bin build_ui    # build the model for the browser

Then open `ui/index.html`. No server needed. Every result on the pages comes from the Rust model.

Tests:

    cargo test                                  # quick tests
    cargo run --release --bin exhaustive_rm15   # 289 million decodes, about 20 seconds
    cargo run --release --bin photo_report      # the photo table below

In Linux or WSL, with [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build):

    tb/run.sh                   # RTL against the Rust model
    tb/run.sh full              # every case in the table below, about 20 minutes
    sby -f formal/rm13.sby      # the proof about the circuit
    RATTLE=/path/to/rattle/rattle bash formal/rattle/run.sh     # the Rattle proof, see formal/rattle/README.md

With Docker, to repeat a layout (the first run downloads the SKY130 files):

    asic/run.sh layout rm_decoder_correlator 20     # design, clock in ns

To make the manual again (needs [Typst](https://typst.app) and two free fonts, see the script):

    bash docs/manual/build.sh all       # also takes the screenshots, with Python Playwright

## Results

**Photo**, 320 x 182 pixels, wrong pixels after noise ([all rows](docs/results/photo_report.txt)):

| Bits flipped | No code | RM(1,5) | No code, same energy as RM(1,5) |
|---|---|---|---|
| 5% | 26.4% | 0.003% | 0.045% |
| 10% | 46.5% | 0.14% | 0.83% |
| 20% | 73.5% | 9.8% | 14.6% |

The code sends 32 bits for every 6, so the last column is the fair one: the plain picture gets the same total energy.

**Hardware**, RM(1,5) decoders laid out on SKY130 HD (130 nm) with LibreLane. Numbers are after layout:

| | Correlator | One butterfly | Parallel |
|---|---|---|---|
| Clocks per word | 34 | 114 | 1 |
| Cell area at a 20 ns clock | 5,378 um2 | 22,848 um2 | 53,317 um2 |
| Worst slack at 20 ns, slow corner (100 C, 1.60 V) | 4.94 ns | 5.33 ns | 12.91 ns |
| Shortest clock tried that met timing, slow corner | 15.5 ns | 15 ns | 9 ns |
| Million words per second at that clock | 1.9 | 0.6 | 111.1 |

DRC, LVS and antenna checks are clean. Some signal edges miss the flow's 0.75 ns target at the slow corner (worst 0.93 ns at
a 20 ns clock). No power numbers, and nothing was manufactured. [Raw reports](docs/results/asic/README.md).

## Proved or tested?

**Proved**, two separate claims about two separate things:

| What | Tool | Claim |
|---|---|---|
| A small RM(1,3) program, [formal/rattle](formal/rattle) | [Rattle](https://github.com/anthropics/rattle) | For every message and any one flipped bit or none, `round_trip` returns the message. It also never overflows, never panics and always finishes |
| The RM(1,3) circuit, `rtl/rm_encoder.sv` with M = 3 and `rtl/rm13_decoder.sv` | SymbiYosys | Every message comes back when at most one bit flips |

Both are shown to be able to fail. Rattle refuses all [six planted mistakes](formal/rattle/results/broken.txt), one of them the
false claim that two flips are repaired. The circuit's check also fails with two flips, as it should.
Neither proof covers the larger decoders.

The Rattle program is a port of the Rust RM(1,3) code, not the same file. The two give the same answer on all 16
messages and all 256 received words (`cargo test --test rattle`).

**Exhaustively tested** (every case was run):

| What | Cases |
|---|---|
| Rust RM(1,3) | 16 messages with every pattern of 0 to 3 errors |
| Rust RM(1,5) | 64 messages with every pattern of 0 to 7 errors: 288,951,872 words, all correct |
| RTL encoders | every message, for 8, 32 and 128 bits |
| RTL `rm13_decoder` against Rust | all 256 words |
| RTL parallel RM(1,5) decoder against Rust | all 4,294,967,296 possible received words |
| RTL correlator and one-butterfly RM(1,5) decoders against Rust | 64 messages with every pattern of 0 to 7 errors, 288,951,872 words each |

**Randomly tested:** the RTL decoders with gaps and resets, the gate lists after layout (2,000 words each, no gate delays), the HQC-sized decoders (5,000 words each), and RM(1,7) in Rust
with as many errors as it is guaranteed to fix.

**Checked against official data:** RM(1,7) with 3 and 5 copies matches the encoder and decoder values published for
HQC-1, HQC-3 and HQC-5, and the official C code on 816 random words. The HQC-1 values also pass through the RTL.

## What I learned

Notes with worked examples and questions: [docs/notes.md](docs/notes.md).

- A fast algorithm does not always give a small circuit. The fast transform with one butterfly is 4 times bigger than
  comparing with one pattern per clock, and 3 times slower.
- The biggest decoder is the most efficient: 10 times the area of the smallest, 34 times the words per clock.
- "The code wins" depends on what you compare. At 10% noise it looks 340 times better, or 6 times with equal energy.
- Many lectures say Mariner 9 sent one 6-bit pixel per codeword. NASA's own guide says its pixels had 9 bits.

## Known limits

- Rattle is an unmaintained research preview with known holes. Its proof trusts Rattle's proof checker and front end.
- Educational only. This is one layer of HQC, with no Reed-Solomon code, no cryptography and no protection against timing attacks.
- The decoders settle each bit as 0 or 1 first. Real receivers do better by keeping the signal strength.
- Beyond the guaranteed number of errors the decoder still answers and does not say it is unsure.

## Sources

HQC specification v5.1 and test data, JPL Technical Report 32-1526 Vol. IV and JPL TM 33-723: links in the
[notes](docs/notes.md). Photo: NASA/JPL-Caltech, [PIA15090](photo/SOURCE.md).
