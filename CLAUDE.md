# mars-to-pqc

Reed-Muller codes from Mariner 9 (1971) to HQC, the code-based key exchange
NIST selected for post-quantum cryptography.

**Demo:** send a photo through a noisy channel and recover it with my decoder.

## Key facts
| Code | Length | Message bits | Min distance | Always corrects |
|---|---|---|---|---|
| RM(1,3) | 8 | 4 | 4 | 1 error |
| RM(1,5) (Mariner 9) | 32 | 6 | 16 | 7 errors |
| RM(1,7) (inside HQC) | 128 | 8 | 64 | 31 errors |

- Encoding: bit i = m0 XOR (parity of (i AND m[rest])).
- Decoding: map 0 -> +1 and 1 -> -1, run a fast Hadamard transform, take the
  entry with the largest magnitude. Its index gives the message, its sign gives m0.
- HQC repeats each RM(1,7) codeword and wraps it in a Reed-Solomon code.
  Confirm the repeat count, bit order and tie-breaking in the current HQC spec.

## Stages
1. Rust RM(1,3) encoder and decoder, with the maths worked by hand
2. Rust RM(1,5) with a fast Hadamard decoder. Test all 64 codewords against every
   pattern of 0-7 errors (4,514,873 patterns each)
3. Image demo: same noise, with and without the code
4. SystemVerilog RM(1,5) decoder. Compare serial and parallel versions, and
   check against Rust with Verilator
5. Rattle: prove RM(1,3) corrects any 1-bit error
6. Scale to RM(1,7) with repetition, matching the HQC spec
7. README, area and timing results, before/after images

## Out of scope for now
Full HQC, Reed-Solomon, side-channel protection. Educational only, not for real security.

## Status
Stages 1 to 3 done (2026-12-23). Next: stage 4 (RTL).

- Stage 2: all 288,951,872 words with 0-7 errors decoded correctly.
- Stage 3: photo page, fair comparison included.
- Mariner 9 used RM(1,5) (JPL TR 32-1526 Vol. IV), but its pixels had 9 bits, not 6 (JPL TM 33-723).

Conventions: m0 is the top bit of the message, position i is bit i of the word, ties go to the
smallest position. All three match HQC spec v5.1, section 3.5.3.
