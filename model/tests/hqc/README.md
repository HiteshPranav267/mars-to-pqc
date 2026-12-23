# HQC test data

From the official HQC repository, <https://gitlab.com/pqc-hqc/hqc>, commit
0b97cb0c70eed06fe1763eeb9b9ef301574b9e8f (v5.1.1), which is in the public domain.

- `hqc-1.txt`, `hqc-3.txt`, `hqc-5.txt`: four lines copied from `kats/ref/hqc-N/intermediates_values`.
  - `encoder_in`: "Reed-Solomon code word", the bytes that go into the Reed-Muller encoder
  - `encoder_out`: "Concatenated code word", what comes out
  - `decoder_in`: "v - Truncate(u.y)", the noisy word the receiver sees
  - `decoder_out`: "Reed-Muller decoding result"
- `hqc-ref-random-1.txt`, `hqc-ref-random-5.txt`: random words and the byte the official C decoder
  gives for each. We made these with `make_random.c`. They are not official test vectors.
