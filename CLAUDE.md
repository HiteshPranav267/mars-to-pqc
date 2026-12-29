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
All 7 stages done (2026-12-24).

- Stage 4: three RM(1,5) decoders. Parallel checked on all 2^32 words, the two serial ones on all 0-7 error patterns.
- Stage 5 done (2026-12-24): Rattle proof in formal/rattle, for a port of the Rust RM(1,3) code. The port is compared with the
  Rust on every input by model/tests/rattle.rs. Built with anthropics/rattle 3237c1496bb7566637d2bacf51c67d8c984d4e56.
  If the port changes: rerun formal/rattle/run.sh and break.sh, then cargo test.
  Extra: SymbiYosys proof of the RM(1,3) RTL.
- Stage 6: RM(1,7) with 3 and 5 copies matches the official HQC v5.1.1 values.
- Stage 7: all three RM(1,5) decoders laid out on SKY130 HD, DRC and LVS clean (docs/results/asic). Shortest clocks that
  met timing: 15.5, 15 and 9 ns (correlator, butterfly, parallel). Open: slow edges at the slow corner, no power numbers,
  RM(1,7) not laid out.
- Page and manual (2026-12-29): `ui/index.html` is now a photo console with five small jobs, the old first page is `ui/bits.html`.
  Manual: docs/Mars_to_PQC_Manual.pdf, built by docs/manual/build.sh. If a page changes, run `build.sh all` and look at the
  numbered marks. `docs/manual/pictures/` and `ui/model.js` are generated and not in git.
- Mariner 9 used RM(1,5) (JPL TR 32-1526 Vol. IV), but its pixels had 9 bits, not 6 (JPL TM 33-723).

Conventions: m0 is the top bit of the message, position i is bit i of the word, ties go to the
smallest position. All three match HQC spec v5.1, section 3.5.3.
