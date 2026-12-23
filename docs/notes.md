# Notes

## Stage 1: RM(1,3) by hand

RM(1,3) sends 4 message bits as 8 bits. The extra bits let the receiver fix 1 flipped bit.

Words are written with position 0 on the left. Messages are written m0 m1 m2 m3.

### 1. Encoding

**Rule:** bit i = m0 XOR parity(i AND m1m2m3)

- i is the position, 0 to 7, written as 3 bits.
- "AND m1m2m3" keeps only the bits of i that the message picks.
- Parity is 1 if an odd number of 1s is left. In SystemVerilog this is `^(i & m)`.
- m0 then flips the whole word, or leaves it alone.

**Example:** message 1011, so m0 = 1 and m1m2m3 = 011 (keep the lower two bits of i).

| i | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| i in binary | 000 | 001 | 010 | 011 | 100 | 101 | 110 | 111 |
| i AND 011 | 000 | 001 | 010 | 011 | 000 | 001 | 010 | 011 |
| parity | 0 | 1 | 1 | 0 | 0 | 1 | 1 | 0 |
| XOR m0 = sent | 1 | 0 | 0 | 1 | 1 | 0 | 0 | 1 |

Sent word: `10011001`.

### 2. Why it can fix 1 error and not 2

The **distance** between two words is the number of positions where they differ.
Any two RM(1,3) codewords are at least 4 apart.

- 1 error: the word is 1 away from the right codeword and at least 3 from any other.
  The right one is clearly nearest.
- 2 errors: the word can be 2 away from several codewords. Nobody can tell which was sent.
- 3 errors: the word is only 1 away from a wrong codeword, so the decoder picks that one.

General rule: minimum distance d always corrects floor((d - 1) / 2) errors. Here floor(3 / 2) = 1.

### 3. From bits to a score

Turn bits into signs: 0 becomes +1 and 1 becomes -1. Multiply two signs together and you get
+1 if the bits agree, -1 if they differ. So multiplying two words position by position and
adding up gives **agreements minus disagreements**.

**Example:** `10111001` against `01100110` (the pattern for 011 with m0 = 0). They agree only at
position 2. That is 1 agreement and 7 disagreements, a score of 1 - 7 = -6.

A score of -6 is good news: if nearly everything disagrees, the *flipped* pattern fits, so m0 = 1.
That is why one score covers two messages, and 8 scores cover all 16.

### 4. The fast Hadamard transform

Working out 8 scores directly takes 8 sums of 8 numbers. The fast version gets all 8 with
12 **butterflies**. A butterfly takes a and b and gives back a + b and a - b.

- Stage 1 pairs positions 1 apart, stage 2 pairs 2 apart, stage 3 pairs 4 apart.
- The upper position gets a + b, the lower one gets a - b.

**Example:** send `10011001`, and noise flips position 2. Received: `10111001`.

| position | signs | after stage 1 | after stage 2 | after stage 3 |
|---|---|---|---|---|
| 0 | -1 | 0 | -2 | -2 |
| 1 | +1 | -2 | -2 | -2 |
| 2 | -1 | -2 | +2 | +2 |
| 3 | -1 | 0 | -2 | **-6** |
| 4 | -1 | 0 | 0 | -2 |
| 5 | +1 | -2 | 0 | -2 |
| 6 | +1 | 0 | 0 | +2 |
| 7 | -1 | +2 | -4 | +2 |

Check the first butterfly: a = -1, b = +1. a + b = 0 goes to position 0, a - b = -2 to position 1.

### 5. Reading the answer

Take the entry furthest from zero. Its position gives m1m2m3, its sign gives m0
(positive means 0, negative means 1).

Here that is entry 3 with -6. So m1m2m3 = 011 and m0 = 1. Decoded: 1011, which is what was sent.

### 6. Ties, and our rule for them

With exactly 2 errors, four entries always tie at +4 or -4. One of the four is the true message.

**Our rule: the smallest entry position wins.** In code this is the `>` in `find_peak`. A later
entry that is only equal does not replace the first one.

**Example:** send 0110 as `00111100`, flip positions 1 and 5, receive `01111000`.
Entries 4, 5, 6 and 7 are -4, +4, +4, +4. We pick entry 4 and answer 1100, which is wrong. The
truth was entry 6.

Over all 448 two-error cases the guess is right in 112, exactly 1 in 4. A different tie rule
could not do better, because the four messages really are equally likely.

3 errors are worse. There is one clear winner and it is always wrong.

### 7. How this lines up with HQC

Checked against the [HQC specification v5.1](https://pqc-hqc.org/doc/hqc_specifications_v5.1.pdf),
section 3.5.3 (dated 2026/11/09, read on 2026-12-23).

| | HQC, RM(1,7) | Here, RM(1,3) |
|---|---|---|
| m0 | top bit of the message byte | top bit of the 4-bit message |
| other message bits | first one pairs with the top bit of i | same |
| tie rule | smallest position wins | same |
| input to the transform | sums of 0s and 1s, entry 0 corrected afterwards | +1 and -1 |
| meaning of a positive peak | m0 = 1 | m0 = 0 |

The last row looks like a clash but is not. HQC counts a 1 bit as positive and we count it as
negative, so every sign flips.

HQC repeats each codeword 3 times (HQC-1) or 5 times (HQC-3 and HQC-5), from Table 7. That is
for stage 6.

Not checked against a NASA document yet: the Mariner 9 figures, (32, 6, 16) and 7 errors.
Wikipedia agrees with them. A primary source is needed before stage 2 relies on them.

### 8. New Rust, compared with C++

| Rust | C++ | Note |
|---|---|---|
| `let x = 1;` / `let mut x = 1;` | `const int x = 1;` / `int x = 1;` | Constant unless you say `mut` |
| `for i in 0..8` | `for (int i = 0; i < 8; i++)` | The end is not included |
| last line without `;` | `return ...;` | A block's last expression is its value |
| `[i32; 8]` | `std::array<int, 8>` | Copied when passed. Out-of-range access stops the program |
| `i as u8` | `static_cast<uint8_t>(i)` | Number types never convert by themselves |
| `\|i\| i + 1` | `[&](int i) { return i + 1; }` | Called a closure |
| `Vec<u8>` | `std::vector<uint8_t>` | |
| `pub` | listing it in the header | Private by default |
| `#[test]` | GoogleTest's `TEST(...)` | Built in, run with `cargo test` |
