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

<details><summary>Check yourself: stage 1</summary>

1. Why can RM(1,3) fix 1 error but not 2?
   *The closest codewords are 4 apart. After 2 errors a word can be equally close to several of them.*
2. The largest entry is -6 at position 3. What was the message, and how many bits flipped?
   *1011. Position 3 gives 011 and the minus sign gives m0 = 1. A score of size 6 means 7 bits against 1, so one error.*
3. Why is a wrong answer after 3 errors worse than a tie?
   *There is one clear winner, so nothing looks wrong.*

</details>

## Stage 2: RM(1,5), the Mariner 9 code

### 1. Same rule, longer word

6 message bits m0 to m5 become 32 bits. Bit i is still m0 XOR parity(i AND m1..m5), with i now
5 bits wide. In the code this is `model/src/rm15.rs`.

**Example:** message 100011. Only the lower two bits of i matter, so the word repeats every 4
positions. It is the stage 1 word `10011001` written four times.

### 2. Where the number 7 comes from

Any two codewords differ in 16 or 32 places. By the rule from stage 1, floor((16 - 1) / 2) = 7.

You can see the same thing in the scores. With no errors, one score is 32 or -32 and the rest are 0.
Each error moves every score by 2, up or down.

- After 7 errors the right score is still at least 32 - 14 = 18 in size.
- Any other score is at most 0 + 14 = 14.
- 18 beats 14, so the right one always wins. With 8 errors both can be 16, which is a tie.

**Example:** send 100011 and flip positions 0 to 6. Score 3 becomes -(32 - 14) = -18. The decoder
reads position 3 = 00011 and a minus sign, so 100011. Correct.

### 3. Trying everything

There are 4,514,873 ways to flip 0 to 7 of 32 bits. Times 64 messages, that is 288,951,872 words.
`exhaustive_rm15` decodes every one, and checks that it visited the right number of patterns.
All were correct. The output is in [results/exhaustive_rm15.txt](results/exhaustive_rm15.txt).

With 8 errors, 647,666,880 of 673,171,200 are right (96.2%). So 7 is where the *guarantee* stops,
not where the code stops being useful.

**A shortcut we did not use.** The code is linear: XOR of two codewords is a codeword. So testing
only the all-zero message would nearly be enough, because other messages behave the same way apart from
ties. We ran all 64 anyway. A bug in the encoder could break that symmetry, and then the shortcut would hide it.

### 4. What NASA's papers say

- The code: "the (32,6) first-order Reed-Muller Code used on Mariner Mars 1969 and 1971 spacecraft".
  H. van Tilborg in JPL Technical Report 32-1526 Vol. IV, August 1971
  ([NTRS 19710024642](https://ntrs.nasa.gov/citations/19710024642), PDF page 94). Mariner 9 is the 1971 one.
- The distance 16 and the 7 errors are not quoted there. They follow from the definition, and our tests confirm them.
- **A correction:** many lectures say each Mariner 9 pixel was 6 bits, one codeword per pixel. NASA's own
  guide says 9 bits per pixel, 512 levels, 832 x 700 pixels (JPL TM 33-723, 1975,
  [NTRS 19760004316](https://ntrs.nasa.gov/citations/19760004316)). So one codeword per pixel is a
  simplification we make in the demo. We did not find how the 9-bit pixels were cut into 6-bit pieces.

### 5. New Rust

| Rust | C++ | Note |
|---|---|---|
| `fn f<const N: usize>(x: &mut [i16; N])` | `template <size_t N> void f(std::array<int16_t, N>& x)` | One copy per length |
| `&x` / `&mut x` | `const T&` / `T&` | Only one `&mut` may exist at a time. The compiler checks |
| `Option<u32>`, `Some(x)`, `None` | `std::optional<uint32_t>` | You cannot forget to check it |
| `checked_add(y)?` | `if (overflow) return std::nullopt;` | `?` returns early on `None` |
| `thread::scope` | `std::jthread` | Threads finish before the scope ends |

<details><summary>Check yourself: stage 2</summary>

1. After 5 errors, what is the smallest the right score can be, and the largest any other can be?
   *32 - 10 = 22, and 10.*
2. Why does the test program also count the patterns it visits?
   *If the loop skipped some, "all correct" would mean nothing. The count is compared with 32 choose k.*
3. The decoder got 96.2% of 8-error words right. Why not say it corrects 8 errors?
   *"Corrects" means always. Some 8-error patterns tie or go wrong.*

</details>

## Stage 3: a photo through noise

### 1. The channel

Each sent bit flips with the same probability, separately from the others. This is called a
**binary symmetric channel**. Our random numbers come from SplitMix64, started from a seed. The same seed
always gives the same noise, so any picture can be made again.

**Example at 10% noise:** a plain pixel arrives intact only if all 6 bits do: 0.9^6 = 53%. So about 47% of
pixels should be wrong. We measured 46.5%.

With RM(1,5) an average of 3.2 of the 32 bits flip. It takes at least 8 to cause trouble, which is
rare. We measured 0.14% wrong pixels.

### 2. Being fair

The code sends 32 bits where the plain picture sends 6. That is 5.3 times the time and energy, so of
course it does better. A fair question is: what if the plain picture used that energy too?

A bit is sent as a pulse, +s or -s, and noise is added. The bit is read wrongly if the noise pushes it
past zero. The chance of that is **Q(s)**, the area under the bell curve beyond s. Five times the
energy makes the pulse only sqrt(5) times taller, because energy goes with height squared.

**Example:** 10% errors means s = 1.28. With 32/6 = 5.33 times the energy, s becomes 1.28 x 2.31 = 2.96.
Q(2.96) = 0.154%. So the stronger plain bits flip 0.154% of the time instead of 10%.

| Bits flipped | No code | 5 copies, vote | RM(1,5) | No code, same energy as RM(1,5) |
|---|---|---|---|---|
| 5% | 26.430% | 0.728% | 0.003% | 0.045% |
| 10% | 46.511% | 5.132% | 0.137% | 0.831% |
| 20% | 73.532% | 30.282% | 9.787% | 14.552% |

(Wrong pixels, seed 1971. All rows: [results/photo_report.txt](results/photo_report.txt).)

The code still wins, but by about 6 times at 10% noise and not by 340 times.

**What this leaves out:** we decide each bit is 0 or 1 before decoding (**hard decision**). A receiver can
keep how strong each pulse was and feed that to the same Hadamard transform (**soft decision**), which does better.
We do not model that.

### 3. New Rust

| Rust | C++ | Note |
|---|---|---|
| `enum Scheme { Plain, ... }` | `enum class` | |
| `match x { ... }` | `switch` | Must cover every case. No fall-through |
| `struct` + `impl` | a class | Data and functions are written separately |
| `include_bytes!("file")` | `#embed` in C++26 | The file becomes part of the program |

<details><summary>Check yourself: stage 3</summary>

1. At 1% noise, about what share of plain 6-bit pixels is wrong?
   *1 - 0.99^6 = 5.9%. We measured 5.75%.*
2. Why does 4 times the energy per bit not make a bit 4 times safer?
   *The pulse only gets 2 times taller, and the error chance follows the bell curve, not a straight line.*
3. Why use the same seed for every scheme?
   *So the comparison is repeatable and no scheme gets a lucky run picked for it.*

</details>
