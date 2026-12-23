# mars-to-pqc

![The RM(1,3) worksheet fixing one flipped bit](docs/worksheet.png)

Reed-Muller codes, from the photos Mariner 9 sent back from Mars to HQC, a post-quantum key
exchange. So far: the smallest version, RM(1,3), with a page that shows every step.

## How to run

You need [Rust](https://rustup.rs). The page also needs `rustup target add wasm32-unknown-unknown`.

    cd model
    cargo test                  # run the tests
    cargo run --bin build_ui    # build the model for the browser

Then open `ui/index.html`. No server needed. Change the message, press received bits to flip
them, and step through the 12 butterflies. The arrow keys move the slider.

To open the page at a particular case, add for example `#m=0110&e=01000100&s=12` to the address:
message, flipped positions (position 0 on the left) and butterflies done.

## Results

RM(1,3): 4 message bits, 8 sent bits, minimum distance 4.

| Errors in the word | Cases | Decoded correctly |
|---|---|---|
| 0 | 16 | 16 |
| 1 | 128 | 128 |
| 2 | 448 | 112 (always a 4-way tie, so a 1 in 4 guess) |
| 3 | 896 | 0 (wrong answer, no warning) |

Ties go to the smallest entry position, the same rule HQC uses.

## Proved or tested?

- **Proved:** nothing yet. A proof in Rattle is planned.
- **Exhaustively tested:** the table above (all 16 messages with every pattern of 0 to 3 errors), the
  minimum distance, the tie rule, and the fast transform against its definition for all 256 words.
- **Randomly tested:** nothing. The code is small enough to try everything.

## What I learned

Notes with worked examples are in [docs/notes.md](docs/notes.md).

## Known limits

- Fixes 1 error per word. With more, it still gives an answer and does not say it is unsure.
- Rust model only, no hardware yet.
- Educational only. Not for real security.
