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

## Stage 4: the decoder in hardware

### 1. Three ways to build it

All three have the same ports and always give the same answer. The files are in `rtl/`.

| | Parallel | One butterfly | Correlator |
|---|---|---|---|
| Idea | every butterfly gets its own hardware | one butterfly used 80 times | no transform, compare with one pattern per clock |
| Clocks from word to answer | 12 | 113 | 33 |
| New word every | 1 clock | 114 clocks | 34 clocks |
| Must remember | all numbers at every stage | 32 numbers of 7 bits | the word and the best score so far |

"One butterfly" is what you would build after reading about the fast transform. The **correlator** looks
like a step backwards: it works out each score from the beginning. But hardware can compare 32 bits at once,
so one score takes one clock.

**Example, correlator:** pattern 3 is `01100110` repeated. XOR with the received word gives a 1 wherever they
differ. Count the 1s: 27. The score is 32 - 2 x 27 = -22, so the size is 22 and the sign is minus. If 22 beats
the best so far, keep it.

**Lesson:** fewer operations is not the same as a smaller circuit. The butterflies do less arithmetic but
must store 32 numbers and be able to reach any two of them.

### 2. Growing the numbers

A signed number of W bits holds -2^(W-1) to 2^(W-1) - 1. The signs +1 and -1 need 2 bits. Every
a + b can double the size, so each stage needs 1 more bit: 2, 3, 4, 5, 6, 7. The final scores go from -32 to
+32 and need 7 bits, because +32 does not fit in 6 (the largest is +31).

### 3. Finding the peak without breaking the tie rule

- Small decoders: look at positions in order and replace the best only if the new one is **larger**. An equal one
  does not replace, so the smallest position stays.
- Parallel decoder: a knock-out tournament. The left player always has the smaller position, so it wins if it is
  larger **or equal**.

### 4. How it is tested

Verilator turns the SystemVerilog into C++. The testbench links the Rust model into the same program, feeds
both the same word and compares the answers.

| Decoder | Received words checked against Rust | Wrong |
|---|---|---|
| Parallel | all 4,294,967,296 possible words | 0 |
| Correlator | 288,951,872: all 64 codewords with every pattern of 0 to 7 errors | 0 |
| One butterfly | the same 288,951,872 | 0 |

All three also get 200,000 random words with random gaps and a reset now and then. For the two serial ones, the
registers inside are compared with the Rust model after every clock (8 million values), because the web page
shows them. Full output: [results/rtl_tests_full.txt](results/rtl_tests_full.txt).

For the serial decoders we did not try every 32-bit word. That would take hours (we measured about 0.2 to 0.7 million words per second), and they are covered for every word
the code promises to fix. To check that the tests can fail, we planted five bugs in copies of the RTL (tie rule in two
places, a subtraction the wrong way round, stopping one position early, OR in place of AND in the encoder). All five
were caught by wrong answers.

**A trap we fell into:** the first time we planted bugs, four of the runs failed because the build was broken and not
because a test noticed anything. Always read why a test failed.

<details><summary>Check yourself: stage 4</summary>

1. The parallel decoder needs 12 clocks per answer. Why can it still take a new word every clock?
   *It is a pipeline. Each stage hands its word on every clock and is free for the next one.*
2. Why do the final scores need 7 bits and not 6?
   *They reach +32. Six signed bits stop at +31.*
3. In the tournament, what goes wrong with `>` in place of `>=`?
   *On a tie the right player would win, which has the larger position. The answer would differ from the model on ties only.*

</details>

## Stage 5: a proof about the RTL

### 1. Testing and proving

A test runs one case at a time. A **proof** treats the inputs as unknowns and shows there is no value that breaks
the rule. SymbiYosys turns the circuit and the rule into one large logic question for a solver: "is there any
input for which this fails?" If the answer is no, that is the proof. If yes, you get the input.

**Example:** the rule is "decoded == message". The solver may choose any 4-bit message and any 8 flips, as long as at
most one flip is a 1. It finds nothing, so the rule holds.

For RM(1,3) there are only 144 cases, so running them all is just as sure. The method is the point: it still
works when there are too many cases to run.

### 2. Is the proof empty?

A proof can pass for a bad reason. If the assumptions contradict each other there are no cases left, and "always true"
means nothing. We check in two ways, in `formal/rm13.sby`:

- `two_flips`: the same rule with 2 flips allowed **must fail**. It does. The solver's example: send 0100, flip
  positions 0 and 1, get 1000.
- `reachable`: the solver must be able to find a real case with no flip and one with a flip. It does.

We also planted a bug (subtracting the wrong way round) and the proof failed.

### 3. What it does not say

- It is about `rtl/rm_encoder.sv` with M = 3 and `rtl/rm13_decoder.sv`. Nothing else.
- It is not a proof of the Rust model. That was tested on all 256 words, and the circuit was compared with it on
  the same 256.

### 4. The Rattle proof: code that will not build unless it is right

Rattle looks like Rust, but a function can carry a **contract**, and the build fails unless the contract is proved.

    pub fn round_trip(message: u8, position: u8) -> u8
        requires { message < 16 }
        ensures { result ≡ message }
    {
        decode(flip(encode(message), position))
    }

`requires` is what the caller must promise. `ensures` is what the function promises back. In C++ you would write
`assert(result == message)`, which checks one run at a time, while it runs. Here it is settled for every run, at build time.

**The proof has two halves.**

1. *The code does this maths.* `specs/Lib.antt` describes the decoder as a formula called `decoded`. Rattle works through the
   code line by line and shows the result equals `decoded word`. It also shows no addition overflows: every value stays
   between -8 and +8.
2. *The maths repairs a flip.* 16 messages times 9 choices (8 flips and none) is 144 cases. The proof checker computes them all.

**Worked example of the numbering.** The 144 cases are numbered 0 to 143, and case c means message c / 9 with choice c % 9.
Case 100 is message 11 (since 11 x 9 = 99) with choice 1, so bit 1 of the codeword for 1011 flips. The checker computes
`decoded` of that word and gets 11.

Put together: code = `decoded`, and `decoded` gives back the message, so the code gives back the message.

**Can it fail?** `formal/rattle/break.sh` plants six mistakes and all are refused. The most useful one breaks a butterfly in the
code *and* in the formula in the same way. Half 1 still holds, and half 2 catches it: the checker needs `true` and computes `false`.

**What it does not say.** It is about the program in `formal/rattle`, a port of the Rust code, not the Rust file. A test compares
the two on every input. It says nothing about the RTL. It trusts Rattle's proof checker, the step that reads the source,
and its models of the processor and Linux. Rattle's own authors list known holes and say not to use it in production.

<details><summary>Check yourself: stage 5</summary>

1. Why include a check that is meant to fail?
   *If it passed too, the rule or the assumption would be broken and the real proof would mean nothing.*
2. What is assumed, and what is asserted?
   *Assumed: at most one flipped bit. Asserted: the decoded message equals the one sent.*
3. Does this proof tell us the Mariner 9 decoder is right?
   *No. That is a different circuit. It was tested against the model, with the coverage listed in stage 4.*
4. In the Rattle proof, why are two halves needed?
   *Computing 144 cases only tells us about the formula. The other half ties the formula to the code that really runs.*
5. `round_trip` is proved. Is `model/src/lib.rs` proved too?
   *No. It is separate code. It was compared with the proved program on all 16 messages and all 256 words.*
6. Why does `round_trip` need `requires { message < 16 }`?
   *A message has 4 bits. For 16 and up the code has no codeword, and the claim would be false.*

</details>

## Stage 6: RM(1,7), the code inside HQC

### 1. One size up

8 message bits become 128. The distance is 64, so 31 errors are always fixed. The rule has not changed:
bit i = m0 XOR parity(i AND m1..m7).

**Example:** the byte 0xcb = 1100 1011. m0 = 1 and m1..m7 = 1001011.
Positions 0 to 7 come out as 1 0 0 1 1 0 0 1. HQC writes position 0 in the top bit of the first byte, so
that byte is 1001 1001 = 0x99. The official test file starts with `99` for this byte, so we agree.

### 2. Repeating the codeword

HQC sends each codeword 3 times (HQC-1) or 5 times (HQC-3 and HQC-5). The decoder does not decode each copy and
vote. It adds the copies first, position by position, and runs one transform on the sums.

**Example:** one position arrives as 0, 0, 1. The signs +1 +1 -1 add up to +1: probably 0, but not
sure. Another arrives as 0, 0, 0, which adds up to +3. The transform then trusts the second three times
as much. A vote would call both 0 and lose that difference.

It matters a lot. From the official test files:

| | Bits flipped | One copy alone decodes correctly | All copies added |
|---|---|---|---|
| HQC-1 | 34.3% | 108 of 138 | 46 of 46 bytes |
| HQC-3 | 35.8% | 186 of 280 | 56 of 56 bytes |
| HQC-5 | 37.3% | 253 of 450 | 90 of 90 bytes |

That is one run of each size, so it shows the idea and is not a failure rate. All of these are past the
guarantee: 3 copies always fix 95 errors out of 384 (25%).

### 3. Checking against the specification

Source: [HQC specification v5.1](https://pqc-hqc.org/doc/hqc_specifications_v5.1.pdf), section 3.5.3, and the
[official code](https://gitlab.com/pqc-hqc/hqc) at commit 0b97cb0c (v5.1.1).

| Question | Answer in the specification | Our code |
|---|---|---|
| Copies | 3, 5, 5 (Table 7) | the same |
| Bit order | m0 is the top bit of the message byte. Position 0 is the top bit of the first byte | the same |
| Sign | bits count as 0 and 1, positive peak means m0 = 1 | 0 is +1 and 1 is -1, so a negative peak means m0 = 1 |
| Tie | smallest position | the same |

**Watch the bit order.** The older HQC code in PQClean puts position 0 in the *bottom* bit of a byte. Version 5.1 uses
the top bit. Code written for one gives wrong bytes with the other.

The official repository has suitable test data: `intermediates_values` lists what goes into and out of the
Reed-Muller encoder and decoder. All three sizes match. The words in it have clear winners, so for ties we also
ran 816 random words through the official C decoder. 184 of them tie, and we agree on all 816.

### 4. What is missing

HQC has a Reed-Solomon code around this one to fix bytes that still come out wrong, and all the
cryptography. We built neither. Real HQC code must also take the same time for every input, so that
an attacker learns nothing from the clock. Our Rust makes no such promise.

<details><summary>Check yourself: stage 6</summary>

1. Why add the copies before decoding, instead of decoding each and voting?
   *Adding keeps how sure we are about each position. In the HQC-1 file only 108 of 138 single copies decode
   correctly, but all 46 sums do.*
2. HQC says a positive peak sets m0, and our code says a negative one does. Who is right?
   *Both. HQC counts a 1 bit as positive and we count it as negative, so all signs are flipped.*
3. Why make extra random tests when the official ones already pass?
   *The official words have a clear winner. They would pass even with the wrong tie rule.*

</details>

## Stage 7: area and timing on SKY130

SKY130 is a real 130 nm chip process from SkyWater with open design files. "HD" is its high density set of ready-made
gates. LibreLane takes the SystemVerilog all the way to a layout using open tools.

### 1. Words you need

- **Synthesis** turns SystemVerilog into a list of gates. Area is known, but wires are only guessed.
- **Layout** places the gates and draws the wires. Now timing includes the real wires.
- **Slack** is the time left over in the slowest path. Negative slack means the clock is too fast.
- **Corner** is a mix of temperature, voltage and how the chip came out. The slow corner is 100 C and 1.60 V.
  A design must work there, so that is the number to quote. The typical corner (25 C, 1.80 V) looks much better.
- **DRC** checks that the layout can be made. **LVS** checks that it is still the same circuit as the gate list.

### 2. Same clock, three decoders

RM(1,5), one copy, 20 ns clock, the same settings for all three.

| | Correlator | One butterfly | Parallel |
|---|---|---|---|
| Cell area after synthesis, um2 | 4,297 | 18,374 | 43,428 |
| Cell area after layout, um2 | 5,378 | 22,848 | 53,317 |
| Whole layout, um | 114 x 114 | 218 x 218 | 327 x 327 |
| Slack after synthesis, slow corner | 5.72 ns | 7.02 ns | 14.71 ns |
| Slack after layout, slow corner | 4.94 ns | 5.33 ns | 12.91 ns |
| Slack after layout, typical corner | 12.35 ns | 12.46 ns | 14.18 ns |
| DRC, LVS and antenna errors | 0 | 0 | 0 |

Area grows by about a quarter in layout. The extra is buffers, the clock tree and small cells that tie down the silicon.

### 3. Which one is best?

Count area and speed together: **area x clocks per word**. Smaller is better.

**Example:**

- Correlator: 5,378 x 34 = 182,852
- One butterfly: 22,848 x 114 = 2,604,672
- Parallel: 53,317 x 1 = 53,317

The parallel decoder is 9.9 times bigger than the correlator but takes 34 times as many words, so it does 3.4 times more
work per um2. If one slow stream is all you have, the correlator is the right choice because it is the smallest. The
one-butterfly decoder loses both ways: 4.2 times bigger than the correlator and 3.4 times slower.

### 4. The shortest clock

We made the clock shorter until the layout failed at the slow corner, in steps of 0.5 ns near the limit.

| | Fails at | Works at | Words per second |
|---|---|---|---|
| Correlator | 15 ns (setup, by 0.06 ns) | 15.5 ns | 1.9 million |
| One butterfly | 14.5 ns (setup, by 0.17 ns) | 15 ns | 0.6 million |
| Parallel | 7.5 ns (hold, by 0.20 ns) | 9 ns | 111 million |

The two serial decoders are limited by **setup**: the slowest path does not finish before the next clock edge.

The parallel one is limited by **hold**: a new value reaches a register so soon that it spoils the old one. Its setup is
fine even at 6 ns. The hold failures are at the input pins, and the flow assumes that inputs change 20% of a clock after the
edge. With a shorter clock that is sooner. **Example:** at 6 ns the input changes at 1.20 ns and reaches the register at 1.61 ns, but
the clock itself needs 1.67 ns to get there. So this limit depends partly on our assumption about the inputs. We did not
try 8 or 8.5 ns.

### 5. What went wrong first

The first correlator layout had 50 pins with edges slower than the 0.75 ns target. The tool had used *delay cells* as
ordinary buffers. Those have a weak output on purpose. Banning them and the smallest buffer (`asic/config.yaml`) fixed the
typical corner, made the circuit 6% smaller and gave 1.9 ns more slack.

**Still open:** at the slow corner some edges miss the target. At 20 ns the worst are 0.79 ns (correlator, 11 pins),
0.91 ns (butterfly, 154 pins) and 0.93 ns (parallel, 37 pins). The library itself allows at least 1.0 ns, so
this is a missed target and not a broken limit, but a chip team would clean it up.

### 6. What was checked, and what was not

- The gate lists after layout were simulated with 2,000 words each and gave the right answers. That checks the logic. The
  gates had no real delays in that simulation, so timing rests on the timing reports.
- Nothing was manufactured.
- We did not measure power. Tool numbers for power need realistic input data, which we did not set up.
- These are the versions for one copy. The HQC-sized RM(1,7) versions were simulated but not laid out.

Raw reports and commands: [results/asic](results/asic/README.md).

<details><summary>Check yourself: stage 7</summary>

1. A decoder has 5 ns of slack at a 20 ns clock. Roughly how fast can it run?
   *About 15 ns, or 67 MHz. The slowest path takes 20 - 5 = 15 ns.*
2. Why quote the slow corner when the typical one looks much better?
   *Some chips come out slow and some run hot. The clock has to work for them too.*
3. The parallel decoder is 10 times bigger. When is it still the better choice?
   *When you need many words per second. Matching it takes 34 correlators, which is 3.4 times more area.*

</details>

## The page and the manual

### 1. Asking for one dot

The page lets you open any dot and see which bits the static flipped. It does not store 58,240 x 32 flips. It works them out again.

The random numbers come from SplitMix64. Its state only ever grows by a fixed step, and the number you get is a scrambled copy of
the state. So after n numbers the state is `start + n x step`, and we can jump there with one multiplication (`Random::skip`).

**Example:** every coded dot uses 32 random numbers. Dot 1,000 starts at number 32,000, so its state is `seed + 32000 x step`.

A test sends the whole photo in one go, then asks for every dot on its own, and compares them.

### 2. Damage

Scratch, Burn and Destroy raise the chance of a flip for the dots you touch (20, 35 and 50 in 100). The random numbers stay the
same. A number that is below 0.10 is also below 0.20, so damage only adds flips and never moves the old ones.
At 50 in 100 every received bit is a coin toss, and no code can help.

### 3. A bug the manual found

The slider on the chip page did nothing. Its handler stopped the race first, which redrew the page and put the slider back,
and read the slider afterwards. The buttons worked, so it was easy to miss. The screenshot for the manual showed tick 0 where we had asked for 40.
Now the value is read first, and `docs/manual/screenshots.py` stops if the clock does not move.

### 4. How the manual is made

`docs/manual/build.sh` runs three things: the Rust model sends the strips of Mars, a script uses the pages in a browser and
takes the pictures, and Typst sets the book. No strip is edited by hand.

<details><summary>Check yourself: the page</summary>

1. Why can the page work out dot 30,000 without the 29,999 before it?
   *The state of the generator grows by the same step each time, so n steps are one multiplication.*
2. You burn a dot that was already wrong. Can the burn make it right again?
   *Not by undoing a flip: more bits flip, none flip back. The decoder could still land on the right word by luck, for
   example when the best score is a tie.*
3. Why does the code not help a destroyed dot?
   *Half of the bits are flipped at random, so what arrives has nothing to do with what was sent.*

</details>
