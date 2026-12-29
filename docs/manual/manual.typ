// The Mars to PQC manual. Build it with: bash docs/manual/build.sh
#import "style.typ": *
#import "cover.typ": *
#show: book
#let half-title(it) = heading(level: 2, supplement: [half], it)

#front-cover

// ---- Title page
#counter(page).update(1)
#page(footer: none, margin: (left: 14mm, right: 18mm, top: 17mm, bottom: 14mm), {
  text(font: head, weight: "bold", size: 25pt)[Mars to PQC]
  v(-3mm)
  text(size: 12pt)[Logbook and User Manual]
  v(6mm)
  grid(columns: (104mm, 1fr), column-gutter: 12mm, {
    grid(columns: (30mm, 1fr), row-gutter: 3mm,
      th[Made by], [Hitesh Pranav Reddy],
      th[This edition], [First edition, December 2026],
      th[Live page], link("https://hiteshpranav267.github.io/mars-to-pqc/")[hiteshpranav267.github.io/mars-to-pqc],
      th[Code], link("https://github.com/HiteshPranav267/mars-to-pqc")[github.com/HiteshPranav267/mars-to-pqc],
      th[Photo], [Channels on Mars seen by Mariner 9, #link("https://images.nasa.gov/details/PIA15090")[PIA15090], NASA/JPL-Caltech])
    v(5mm)
    note[For learning only][This is one layer of a key exchange and not a complete one. Do not protect anything real with it.]
  }, block(fill: shade, inset: 5mm, width: 100%, {
    text(font: head, weight: "bold", size: 11pt)[Where to start]
    v(1mm)
    set text(size: 9.6pt)
    let go(q, l, t) = (q, link(l, t))
    grid(columns: (1fr, auto), row-gutter: 3mm, column-gutter: 4mm,
      ..go([You want to play first], <console>, [Chapter 3]),
      ..go([You want to know why it works], <works>, [Chapter 2]),
      ..go([You are here for the chips], <chips>, [Chapter 5]),
      ..go([You are here for the Rust], <rust>, [Chapter 6]),
      ..go([You want to know what is proved], <proved>, [Chapter 7]),
      ..go([You want to run it], <run>, [Chapter 8]),
      ..go([You only need a reminder], <quick>, [Appendix A]))
  }))
  v(1fr)
  received("strip-11", strip-size, 100%)
  v(-1mm)
  text(size: 9pt, fill: faded)[Every chapter opens with the same strip of Mars, sent by the program in this project. The static gets weaker
    with each chapter. No line was retouched, on the covers either.]
})

// ---- Contents
#page(margin: (left: 14mm, right: 18mm, top: 13mm, bottom: 17mm))[
  #metadata("contents") <contents>
  #text(font: head, weight: "bold", size: 21pt)[Contents]
  #v(-1mm)
  #context {
    let chapters = query(heading.where(level: 1))
    grid(columns: (46mm, 9mm, 1fr, auto), align: horizon, column-gutter: 4mm, row-gutter: 1.5mm,
      ..chapters.enumerate().map(((i, c)) => {
        let after = query(heading.where(level: 2).after(c.location()))
        let end = if i + 1 < chapters.len() { chapters.at(i + 1).location().page() } else { 9999 }
        let parts = after.filter(h => h.location().page() < end).map(h => link(h.location(), h.body))
        (block(width: 46mm, height: 9.4mm, clip: true, received("strip-" + str(i + 1), strip-size, 46mm)),
          text(font: head, weight: "bold", size: 15pt, fill: oxide, numbering(c.numbering, ..counter(heading).at(c.location()))),
          { set par(leading: 0.4em)
            link(c.location(), text(font: head, weight: "bold", size: 10.5pt, c.body)); linebreak()
            text(size: 7.8pt, fill: faded, parts.join([, ])) },
          link(c.location(), text(font: head, weight: "bold", size: 10pt, str(counter(page).at(c.location()).first()))))
      }).flatten())
  }
]

= The Trouble with Static

#opening-aside[Mariner 9 used this code in 1971, says JPL Technical Report 32-1526. Its real dots had 9 bits, not 6. One dot per
  code word is a simplification for this project.]
A radio signal from another planet arrives very weak, and static flips some of its 0s and 1s. Nobody at the receiving
end can see which ones. And asking a spacecraft to say it again costs time, energy, and sometimes a second chance that never comes.

So the sender adds a few extra bits, chosen by a rule. If some bits are damaged, the receiver can still work out what was meant.
The rule is called an *error-correcting code*. This project takes one such code and follows it for 55 years: from Mariner 9 in
1971 to HQC, a method for exchanging secret keys that NIST selected to hold against quantum computers.

#wide-title[Same photo, same static]

#wide(grid(columns: 3, column-gutter: 3.4mm, ..(("sent", [*What Mars sent.* 58,240 dots, 64 shades of grey]),
  ("bare", [*Sent as it is.* One bit in ten flips, and 27,088 dots are wrong]),
  ("coded", [*Sent with the code.* One bit in ten flips, and 80 dots are wrong])).map(((n, c)) => {
    received(n, data.photo, 100%); v(-1.5mm); text(size: 9pt, c) })))

The right photo was not touched up, and nothing was sent twice. It needed more bits, though: 32 for each dot instead of 6.
Whether that is a fair deal is a good question, and #link(<fair>)[Chapter 4] answers it.

== What you get

#table-style(columns: (47mm, 1fr),
  th[Part], th[What it does],
  [A set of pages], [Receive the photo, damage it, repair it and look inside. They run in any browser],
  [A Rust model], [The code itself, small enough to read in an evening. Everything else is compared with it],
  [Three circuits], [The decoder in SystemVerilog, built three ways and taken to a finished chip layout],
  [Two proofs], [One about a small program, one about a small circuit: any single flipped bit is repaired])

== One code, three sizes

#table-style(columns: (1fr, auto, auto, auto, 1.25fr), align: (start, end, end, end, start),
  th[Name], th[Message], th[Sent as], th[Always repairs], th[Where you meet it],
  [RM(1,3)], [4 bits], [8 bits], [1 flip], [Small enough to do by hand, and proved],
  [RM(1,5)], [6 bits], [32 bits], [7 flips], [Mariner 9, and the photo above],
  [RM(1,7)], [8 bits], [128 bits], [31 flips], [Inside HQC, sent 3 or 5 times over])

RM stands for Reed and Muller, who published it in 1954. The rule is the same for all three sizes. Only the length changes.

= How a Broken Message Repairs Itself <works>

#opening-aside[You can follow this chapter on the page #link("https://hiteshpranav267.github.io/mars-to-pqc/bits.html")[Eight bits].]
Suppose you could only ever say one of two words, _aaaaaaaa_ or _bbbbbbbb_. If somebody hears _aaabaaaa_, they still know which
one you meant. That is the whole idea. *Use only a few words, and make them very different from each other.* The number of
places in which two words differ is called their *distance*.

== Making the eight bits

The small code has 16 messages, m0 m1 m2 m3, and gives each one a word of eight bits. For each position from 0 to 7:

+ Write the position in binary. Keep only the bits that m1, m2 and m3 pick.
+ Count the 1s that are left. An odd count gives 1, an even count gives 0.
+ If m0 is 1, swap the result.

Take the message *1011*. Then m0 is 1, and 011 picks the lower two bits of every position.

#wide(table-style(columns: (1.7fr,) + (1fr,) * 8, align: (start,) + (center,) * 8,
  th[Position], ..range(8).map(i => th(str(i))),
  [In binary, picked bits in red], ..("000", "001", "010", "011", "100", "101", "110", "111").map(b => [#b.at(0)#text(fill: oxide, weight: "bold", b.slice(1))]),
  [Odd number of 1s?], [0], [1], [1], [0], [0], [1], [1], [0],
  [Swapped, because m0 is 1], ..(1, 0, 0, 1, 1, 0, 0, 1).map(b => strong(str(b)))))

So 1011 is sent as `10011001`. Any two of the 16 words made this way differ in at least 4 places.

== Finding the damage

#aside(dy: 10.5mm)[Swapping m0 swaps every bit. So one score is enough for two messages.]
Static flips position 2, and `10111001` arrives. The receiver compares it with every word it knows and gives each a *score*: places
that agree minus places that differ.

Against `01100110`, the word for 0011, only position 2 agrees. That makes 1 − 7 = *−6*. A score that far below zero is good news. Nearly
everything differs, so the exact opposite must be right, and that is the word for *1011*. The message is back, and since position 2 is
the one place that does not fit, the receiver even knows which bit was hit.

== The quick way

#let bf = {
  let cols = ((-1, 1, -1, -1, -1, 1, 1, -1), (0, -2, -2, 0, 0, -2, 0, 2), (-2, -2, 2, -2, 0, 0, 0, -4), (-2, -2, 2, -6, -2, -2, 2, 2))
  let x(c) = 9mm + c * 26mm
  let y(r) = 8.5mm + r * 5.7mm
  let s(v) = if v > 0 { "+" + str(v) } else if v < 0 { "−" + str(-v) } else { "0" }
  box(width: 97mm, height: 50mm, {
    for stage in range(3) {
      let gap = calc.pow(2, stage)
      for r in range(8) {
        let partner = if calc.rem(calc.quo(r, gap), 2) == 0 { r + gap } else { r - gap }
        let hot = (stage == 0 and r in (2, 3)) or (stage == 1 and r in (1, 3)) or (stage == 2 and r in (3, 7))
        let st = if hot { 1.1pt + oxide } else { 0.5pt + shade.darken(30%) }
        for to in (r, partner) { place(line(start: (x(stage) + 5mm, y(r)), end: (x(stage + 1) - 5mm, y(to)), stroke: st)) }
      }
    }
    for (c, title) in ([signs], [1 apart], [2 apart], [4 apart]).enumerate() {
      place(dx: x(c) - 10mm, dy: 1mm, box(width: 20mm, align(center, text(size: 8.4pt, fill: faded, title))))
      for (r, v) in cols.at(c).enumerate() {
        let win = c == 3 and r == 3
        place(dx: x(c) - 5mm, dy: y(r) - 2.4mm, box(width: 10mm, height: 4.8mm, fill: if win { oxide } else { none },
          align(center + horizon, text(font: mono, weight: "bold", size: 9.5pt, fill: if win { bone } else { ink }, s(v)))))
      }
    }
    for r in range(8) { place(dx: -2mm, dy: y(r) - 1.5mm, text(size: 8pt, fill: faded, str(r))) }
  })
}
#grid(columns: (1fr, 97mm), column-gutter: 5mm, [
  Working out every score one by one is slow. Instead, write each 0 as +1 and each 1 as −1, and do small steps called
  *butterflies*: take two numbers a and b, put a + b in the upper place and a − b in the lower one.

  Twelve butterflies give all eight scores. This is the *Hadamard transform*.

  The winner is the number furthest from zero: *−6 at position 3*. Position 3 is 011, so that is m1 m2 m3. The minus sign says m0 is 1. Together: 1011.
], bf)
== Where it stops

#table-style(columns: (auto, 1fr),
  th[Flips in 8 bits], th[What the receiver says],
  [0 or 1], [The right message, always],
  [2], [Four messages fit equally well. It takes the first, which is right in one case out of four],
  [3], [One message fits best, and it is the wrong one. There is no warning])

If any two words differ in at least _d_ places, a code always repairs (_d_ − 1) / 2 flips, rounded down. The 32-bit words of Mariner 9 are 16 apart, which
gives *seven*. After seven flips the right word still scores at least 18, and no other can have more than 14.

= Receiving the Photo <console>

#opening-aside[Nothing to install. The page works on a phone, with a keyboard, and without a network once it has loaded.]
Open #link("https://hiteshpranav267.github.io/mars-to-pqc/")[hiteshpranav267.github.io/mars-to-pqc] and press #key[Receive the photo].
It arrives line by line, and it is not pretty. A guide then gives you five small jobs, and shows each knob when you need it.

#wide-title[The guide]

#wide(grid(columns: (124mm, 1fr), column-gutter: 7mm, shot("guide"), {
  v(1mm)
  legend(
    [*The photo.* It stays in sight, on a phone too.],
    [*The printout* says in plain words what you are looking at.],
    [*Your job.* It notices by itself when you have done it.],
    [*The knob you need* has a yellow frame.],
    [*Skip the guide* shows all the knobs at once.])
}))

The five jobs: switch on the code, find the static that beats it, compare both halves, damage the photo, and open up one dot.

#wide-title[All the knobs]

#wide(grid(columns: (128mm, 1fr), column-gutter: 7mm, shot("console"), {
  set text(size: 9.6pt)
  legend(
    [*Repair code.* Off, on, or half and half.],
    [*Yellow line.* Drag it. Left is without the code, right is with it.],
    [*Static.* How many bits in 100 arrive flipped.],
    [*Touch.* Look closer, or rub damage into the photo.],
    [*Undo* the damage.],
    [*Send it again*, with new static.],
    [*Your own photo.* It never leaves your computer.],
    [*Start the guide again.*],
    [*Wrong dots*, counted, not estimated.])
}))

#table-style(columns: (auto, auto, 1fr),
  th[Rub with], th[Bits that flip there], th[What to expect],
  [Scratch], [20 in 100], [The code repairs about nine dots out of ten],
  [Burn], [35 in 100], [Most dots are lost, with or without the code],
  [Destroy], [50 in 100], [Nothing is left of the message, so no code can help])

#pagebreak(weak: true)
== Inside one dot

Choose #key[Look closer] and tap the photo. This panel shows how that single dot travelled.

#wide(grid(columns: (112mm, 1fr), column-gutter: 7mm, shot("dot"), {
  set text(size: 9.6pt)
  legend(
    [The grey you get without the code.],
    [Its 6 bits. Red ones flipped.],
    [The grey you get with the code.],
    [Its 32 bits. *Press any bit to flip it yourself.*],
    [How well the best and the second best word fit.],
    [Takes this dot to the page One dot.])
}))

#note[Try this][Flip more bits until _Right_ turns into _Wrong_. As long as the total stays at seven or fewer you cannot win, wherever you flip them.]

== On a phone, by keyboard

#grid(columns: (1fr, 26mm), column-gutter: 6mm, [
  *Phone.* The photo stays at the top while you scroll through the knobs.

  *Keyboard.* #key[Tab] moves from knob to knob. On the photo, the arrow keys move a marker, #key[Shift] makes it jump ten dots,
  and #key[Enter] opens or damages the dot under it. On the yellow line, the arrow keys slide it.

  *Words with dots under them* explain themselves when you tap them.

  *Links you can share.* Add `#rate=15&seed=7` to the address to set the static and which bits it hits. The same seed always gives the
  same static, on every computer.
], image("figures/phone.png", width: 26mm))

= Five More Stops

The other pages take the photo apart. Each one starts with something to press. Details stay folded until you open them.

#wide-title[One dot]

#wide(grid(columns: (78mm, 1fr), column-gutter: 7mm, shot("one-dot"), {
  legend(
    [*Press bits to flip them.* The buttons below them flip 7, 8 or 12 at random.],
    [*The verdict.* Repaired, or fooled. It also keeps your record.],
    [*What the receiver sees.* One bar for each pair of patterns. The black one won.])
  v(2mm)
  note[Try this][Flip eight. The black bar can now be caught by the others. In a run of every possible case, 96.2% of all 8-flip words were still
    repaired, but eight is no longer a promise.]
}))

#pagebreak(weak: true)
#wide(grid(columns: (1fr, 1fr), column-gutter: 9mm, [
  #half-title[Eight bits]
  #shot("eight-bits")
  This is Chapter 2 with buttons. Flip one bit and the decoder names it. Flip two and it has to guess. Flip three and it is
  wrong without knowing it.

  #shot("butterflies")
  Open _How does the decoder find the flip?_ and press #key[Next] to do the twelve butterflies one at a time.
], [
  #half-title[A fair test] <fair>
  #shot("fair-test")
  The code sends 32 bits for every 6, so it uses 5.3 times the energy. What if the plain photo got that much too? Then its few bits
  would be stronger, and flip less often.

  Place your bet, then look. At 10% static the code still wins, but only by about *6 times* (0.14% wrong dots against 0.83%), and not by the
  340 times that the first page suggests.
]))

#pagebreak(weak: true)
#wide(grid(columns: (1fr, 1fr), column-gutter: 9mm, [
  #half-title[On a chip]
  #shot("race")
  Three circuits decode the same word. Press #key[Start the race], or move the clock one tick at a time. Under the race you can open each
  circuit and see its registers. A testbench checked those numbers against the SystemVerilog, tick by tick.

  #link(<chips>)[Chapter 5] says who wins, and why it is not who you would expect.
], [
  #half-title[Quantum-safe keys]
  #grid(columns: (64mm, 1fr), column-gutter: 4mm, shot("keys"), {
    set text(size: 8.8pt)
    legend([*Static*, up to half of all bits.], [*Copies.*], [*Real data* from HQC.], [*Did it work?*], [*The sum* of all copies.])
  })
  In HQC two computers hide a secret in static on purpose. Only the one with the key can take most of the static away. What is left
  is still a lot: about a third of the bits are wrong. The code has to manage the rest. The copies are added up before decoding, so part of the static
  cancels.

  #strong[Try this:] turn the static up until the byte is lost, then add copies to get it back.
]))

= Three Chips for One Job <chips>

#opening-aside[Everything here is RM(1,5): 32 bits in, 6 bits out.]
The decoder is also written in SystemVerilog, three times. All three versions have the same connections and always give the same answer. The
question was which one to build if it has to be small.

== The three ideas

*Parallel* gives every butterfly its own hardware, 80 of them in five rows. A new word can enter with every tick of the clock.

*One butterfly* has a single one and uses it 80 times. This is what you would build after reading about the quick way in Chapter 2.

*Correlator* ignores the quick way. With each tick it compares the word with one pattern, all 32 bits at once, and remembers
the best so far.

#v(2mm)
#wide(grid(columns: (auto, 1fr), column-gutter: 9mm, align: bottom, {
  let die(n, w, t) = align(bottom, { image("figures/die-" + n + ".png", width: w); v(-1mm); text(size: 8.6pt, t) })
  grid(columns: 3, column-gutter: 4mm, die("correlator", 12mm, [Correlator \ 114 µm]), die("butterfly", 22.9mm, [One butterfly \ 218 µm]),
    die("parallel", 34.4mm, [Parallel \ 327 µm]))
}, text(size: 8.8pt, fill: faded)[The three finished layouts, drawn to one scale. The number is the length of one side.]))

#pagebreak(weak: true)
== What they cost

#table-style(columns: (1fr, auto, auto, auto), align: (start, end, end, end),
  th[After layout], th[Correlator], th[One butterfly], th[Parallel],
  [Cell area, µm²], [*5,378*], [22,848], [53,317],
  [Ticks per word], [34], [114], [*1*],
  [Area × ticks], [182,852], [2,604,672], [*53,317*],
  [Shortest clock that passed], [15.5 ns], [15 ns], [9 ns],
  [Million words per second], [1.9], [0.6], [*111.1*])

*The one-butterfly decoder loses twice.* It is 4.2 times bigger than the correlator and 3.4 times slower. It does less arithmetic,
but it has to store 32 numbers and reach any two of them, and in hardware that costs more than comparing 32 bits at once.

*The biggest one is the most efficient.* Parallel has ten times the area of the correlator and takes 34 times as many words. If you need one slow
stream, build the correlator. If you need many words, build the parallel one.

== From code to layout

#aside(dy: 10.5mm)[SKY130 is a real 130 nm process with open design files. Nothing in this project was manufactured.]
All three went through LibreLane, a set of open tools that turns SystemVerilog into a layout, with the same settings and a 20 ns clock. The usual
checks are clean: the layout can be made (DRC), it is still the same circuit (LVS), and there are no antenna errors. A clock counts as passed only
if it also works in the slow corner, at 100 °C and 1.60 V.

Two things are not perfect. Some signal edges are slower than the 0.75 ns target in the slow corner, 0.93 ns at worst with the 20 ns clock.
And the limit of the parallel decoder depends partly on when we assume its inputs change.

= Why Rust <rust>

#opening-aside[Most of this could be written in C++. This chapter shows where Rust made it easier to trust, and where it did not matter.]
Rust is a language for the same jobs as C and C++, with a compiler that is much harder to please. Here it does one job for everybody: *it is the
answer sheet*. There is one encoder and one decoder, and everything else has to agree with them.

== One model, four users

#{
  let b(t, s) = box(width: 100%, height: 17mm, fill: shade, inset: 2mm, align(center + horizon, { set par(leading: 0.5em); text(font: head, weight: "bold", size: 9.4pt, t); linebreak(); text(size: 8.6pt, s) }))
  block(width: 100%, {
    align(center, box(fill: oxide, inset: (x: 7mm, y: 2.6mm), text(font: head, weight: "bold", fill: bone, size: 11pt)[model/src: one encoder, one decoder]))
    v(-3.4mm)
    grid(columns: (1fr,) * 4, column-gutter: 3mm, ..range(4).map(_ => align(center, line(angle: 90deg, length: 5mm, stroke: 1.2pt + oxide))))
    v(-3.4mm)
    grid(columns: (1fr,) * 4, column-gutter: 3mm, b([Tests], [cargo test]), b([Big runs], [289 million words]), b([Hardware checks], [linked into the C++ testbench]), b([The pages], [WebAssembly in your browser]))
  })
}

The testbench calls the Rust decoder directly, as if it were a C function, and feeds the circuit and the model the same word. The pages load the same
code as WebAssembly, about 147 KB including the photo. If a page, a test and a chip agree, they agree with the same few lines.

== The encoder, line by line

#block(sticky: true)[This is the complete encoder for the Mariner code, from `model/src/rm15.rs`. It is the recipe of Chapter 2.]

```rust
pub fn encode(message: u8) -> u32 {
    let m0 = (message >> 5) & 1;
    let rest = message & 0b011111;
    let mut word = 0;
    for i in 0..LENGTH {
        let bit = m0 ^ crate::parity(i as u8 & rest);
        word |= (bit as u32) << i;
    }
    word
}
```

#table-style(columns: (auto, 1fr, 1fr),
  th[Line], th[What it does], th[In C++],
  [1], [Takes 8 bits, gives back 32. The type comes after the name], [`uint32_t encode(uint8_t message)`],
  [2, 3], [Splits off m0. `let` makes a value that cannot change], [`const uint8_t m0 = ...`],
  [4], [`mut` is needed because this one does change], [Every variable can change unless you say `const`],
  [5], [Counts 0 to 31. The end is not included], [`for (int i = 0; i < 32; i++)`],
  [6], [Parity of the picked bits, swapped if m0 is 1], [The same],
  [7], [Number types never convert by themselves, so `as` must say it], [Converts silently],
  [9], [The last line without a semicolon is the result], [`return word;`])

== One transform, every size

#block(sticky: true)[The photo needs a transform of length 32 and HQC one of length 128. There is a single function for both, in `model/src/transform.rs`:]

```rust
pub fn hadamard_in_place<const N: usize>(values: &mut [i16; N]) {
    let mut gap = 1;
    while gap < N {
        for block in (0..N).step_by(2 * gap) {
            for top in block..block + gap {
                let a = values[top];
                let b = values[top + gap];
                values[top] = a + b;
                values[top + gap] = a - b;
            }
        }
        gap *= 2;
    }
}
```

*Line 1:* `const N` is like a C++ template: the compiler makes one copy for each length. `&mut` lends the array to the function so that it can change it,
and the compiler makes sure nobody else is using it meanwhile. *Lines 6 to 9* are one butterfly. *Lines 2 and 12:* the partners are 1 apart, then 2, then 4, up to N / 2.
If an index were ever outside the array, the program would stop at once and not read somebody else's memory.

== Every case, on purpose

#block(sticky: true)[To test the promise of seven flips, the program walks through every way to choose up to 7 of 32 positions. This finds the next pattern:]

```rust
pub fn next_pattern(pattern: u32) -> Option<u32> {
    if pattern == 0 {
        return None; // there is only one way to choose nothing
    }
    let lowest = pattern.isolate_lowest_one(); // 0b1100 gives 0b0100
    // checked_add gives None if the sum does not fit in 32 bits. `?` passes that on.
    let carried = pattern.checked_add(lowest)?;
    Some(carried | (((pattern ^ carried) >> 2) / lowest))
}
```

*Line 1:* `Option` means "a number, or nothing". The caller cannot use the number without first checking that there is one. *Line 7* is the best one. After the
last pattern the sum no longer fits in 32 bits. C++ would wrap around without a word and start again from a wrong place. Here it ends the search.

#grid(columns: (1fr, auto), column-gutter: 6mm, align: horizon, [
  The result: 4,514,873 patterns times 64 messages is *288,951,872 words, every one decoded correctly*. The run then adds all 673 million
  8-flip words. Both together took 19.6 seconds on a laptop, with four threads. The program also compares the number of patterns with
  the formula, because "all correct" means nothing if some were skipped.
], stamp[Every case])

#pagebreak(weak: true)
== Ask for any dot

When you open a dot, the page must know exactly which of its bits flipped. It does not store them. The static comes from a random number
generator that can jump: skipping any number of steps takes one multiplication.

```rust
pub fn skip(&mut self, count: u64) {
    self.0 = self.0.wrapping_add(STEP.wrapping_mul(count));
}
```

So dot number 30,000 is worked out on its own, and a test compares this with one long transmission for all 58,240 dots. The word `wrapping`
says that going past the largest number is intended here. Without it, a test build would stop with an error.

== What Rust does not do

- It does not prove that the decoder is right. A program can follow every rule of the language and still give wrong answers. That is what the next chapter is for.
- It does not cover everything. Where the C++ testbench hands over a raw pointer, the compiler cannot check it, and the code is marked `unsafe`.
- Its speed is nothing special. Careful C++ would be about as fast.
- It makes no promise about secrets. Real HQC code must take the same time for every input. This code does not try to.

= Proved, Tried, Sampled <proved>

#opening-aside[Three words, used with care in this project. *Proved:* no case can fail. *Every case:* all of them were run. *Sampled:* some were run.]
"It works" can mean many things. This chapter says which kind of "works" belongs to which part. A proof about one thing says nothing about the next.

== Two proofs

#grid(columns: (1fr, auto), column-gutter: 5mm, align: horizon, [
  Both are about the small eight-bit code, and they are separate. *The circuit*, `rtl/rm_encoder.sv` and `rtl/rm13_decoder.sv`, was proved with SymbiYosys: every
  message comes back if at most one bit flips. *The program* in `formal/rattle` was proved with Rattle, a language that looks like Rust, but where a function
  can make a promise and the build fails unless the promise is proved.
], stamp[Proved])

#text(size: 9pt)[This is the promise, from `formal/rattle/src/main.rt`:]
```rust
pub fn round_trip(message: u8, position: u8) -> u8
    requires { message < 16 }
    ensures { result ≡ message }
{
    decode(flip(encode(message), position))
}
```
*Line 2* is what the caller must respect: a message has 4 bits. *Line 3* is what the function promises: you get your message back. *Line 5* encodes, flips one
bit or none, and decodes. It is also proved that nothing overflows, nothing crashes and it always finishes.

#note[What the Rattle proof does not cover][The proved program is a port of the Rust code. It is not the same file. A test compares the two on all 16 messages and all 256 received
  words, and they agree. The proof says nothing about the Rust file itself, the bigger codes or the chips. Rattle is an unmaintained research
  preview with known holes, and you have to trust its checker.]

A proof that cannot fail is worthless, so both were attacked. Rattle refused all six planted mistakes, one of them the false claim that two flips are
repaired. The circuit's check also fails if two flips are allowed, as it should.

#v(3mm)
#wide(grid(columns: (1fr, 1fr), column-gutter: 9mm, [
  #half-title[Every case was run]
  #table-style(columns: (1fr, auto), align: (start, end),
    th[What], th[Cases],
    [Rust, 8 bits: every message with 0 to 3 flips], [all],
    [Rust, 32 bits: every message, 0 to 7 flips], [288,951,872],
    [Circuits: every message, all three encoders], [all],
    [8-bit circuit: every possible word], [256],
    [Parallel decoder: every possible word], [4,294,967,296],
    [The other two: every message, 0 to 7 flips], [288,951,872 each])
  #text(size: 8.8pt, fill: faded)[Every circuit is compared with the Rust model, word by word.]
], [
  #half-title[Some cases were run]
  #table-style(columns: (1fr, auto), align: (start, end),
    th[What], th[Random words],
    [All three decoders, with gaps in the input and resets in the middle], [200,000 each],
    [The gates after layout, without real gate delays], [2,000 each],
    [HQC-sized decoders], [5,000 each],
    [Rust RM(1,7), with as many flips as it promises to repair], [sampled],
    [Rust RM(1,7) with 3 and 5 copies, against the official HQC program], [816])
  #text(size: 8.8pt, fill: faded)[Of the 816 words, 184 are ties, where two decoders are most likely to differ. The values published for HQC-1, HQC-3 and HQC-5 match too.]
]))

== The photo, in numbers

#aside(dy: 10.5mm)[Wrong dots of 58,240, seed 1971. The last column is the fair comparison.]
#table-style(columns: (1fr, auto, auto, auto, auto), align: (start, end, end, end, end),
  th[Bits flipped], th[No code], th[5 copies, vote], th[RM(1,5)], th[No code, same energy],
  [5%], [26.430%], [0.728%], [*0.003%*], [0.045%],
  [10%], [46.511%], [5.132%], [*0.137%*], [0.831%],
  [20%], [73.532%], [30.282%], [*9.787%*], [14.552%])

= Running It Yourself <run>

#opening-aside[*Black box:* you type it. \ *Paper with holes:* the program prints it, or it is code.]
The live page needs nothing. To change the code or repeat a check, get a copy of the project.

== The pages

You need #link("https://rustup.rs")[Rust]. This book was made with version 1.98.1.

```sh
git clone https://github.com/HiteshPranav267/mars-to-pqc
cd mars-to-pqc/model
rustup target add wasm32-unknown-unknown
cargo run --bin build_ui
```

Then open `ui/index.html` with a double click. The last command turns the Rust model into `ui/model.js`. Run it again after changing the model.

== The tests

```sh
cargo test                                  # quick tests, a few seconds
cargo run --release --bin exhaustive_rm15   # every pattern of 0 to 8 flips, about 20 seconds
cargo run --release --bin photo_report      # the photo table of Chapter 7
```
#block(sticky: true)[The second one ends like this:]
```txt
0-7 errors: 4514873 patterns x 64 messages = 288951872 decodes, all correct
took 19.6 s
```

== The circuits

In Linux, or in WSL on Windows, with #link("https://github.com/YosysHQ/oss-cad-suite-build")[OSS CAD Suite] installed. From the project folder:

```sh
tb/run.sh                 # circuits against the Rust model
tb/run.sh full            # every case in Chapter 7, about 20 minutes
sby -f formal/rm13.sby    # the proof about the small circuit
```
Two of them need more. A layout needs Docker, and downloads the SKY130 files the first time. The Rattle proof needs Rattle, built from the exact commit named in
`formal/rattle/README.md`.
```sh
asic/run.sh layout rm_decoder_correlator 20     # design, clock in ns
RATTLE=/path/to/rattle/rattle bash formal/rattle/run.sh
```

== What is where

#table-style(columns: (auto, 1fr, auto, 1fr),
  th[Folder], th[Inside], th[Folder], th[Inside],
  [`model/`], [The Rust model, its tests and tools], [`asic/`], [Scripts for the chip layouts],
  [`ui/`], [The pages], [`photo/`], [The Mars photo and its source],
  [`rtl/`], [The circuits in SystemVerilog], [`docs/`], [Notes, results and this book],
  [`tb/`, `formal/`], [Testbenches, proofs], [`docs/manual/`], [`build.sh` makes this book again])

= When Something Goes Wrong

#opening-aside[Not listed here? Open an issue on #link("https://github.com/HiteshPranav267/mars-to-pqc/issues")[GitHub] with what you typed and what it answered.]
Most trouble comes from a missing tool or from typing a command in the wrong folder.

#wide-title[What you see, what to do]

#wide(table-style(columns: (1fr, 1.2fr),
  th[You see], th[Do this],
  [_The model has not been built yet_ on a page], [Run `cargo run --bin build_ui` in the `model` folder, then reload],
  [_target may not be installed_, while building the pages], [Run `rustup target add wasm32-unknown-unknown`],
  [_wasm file not found_], [You are in the wrong folder. Go to `model` first],
  [_That file could not be read as a picture_], [Save the picture as JPEG or PNG and try again],
  [`tb/run.sh` does nothing useful in PowerShell], [The hardware scripts need Linux. Open WSL and run them there],
  [_verilator: command not found_], [Switch on OSS CAD Suite in this window: `source` its `environment` file],
  [Your own photo looks coarse], [It is shrunk to at most 320 dots a side and 64 greys. One dot is one message]))

== Known limits

- *A clean static.* Every bit flips with the same chance. Real radio noise comes in bursts.
- *Yes or no.* Each bit is settled as 0 or 1 first. A real receiver also uses its strength.
- *No warning.* With too many flips the decoder still answers, and sounds just as sure.
- *One layer of HQC.* No Reed-Solomon, no cryptography, no defence against timing attacks.
- *Chips on paper.* Nothing manufactured, no power numbers, no layout for RM(1,7).

#counter(heading).update(0)
#set heading(numbering: "A.1")

= Quick Guide <quick>

#set text(size: 9.6pt)
#wide(grid(columns: (1fr, 1fr), column-gutter: 9mm, [
  #th[On the first page]
  #table-style(columns: (auto, 1fr),
    th[To do this], th[Use],
    [See the damage], [Repair code #key[Off]],
    [Repair it], [Repair code #key[On]],
    [Compare], [#key[Half], then drag the yellow line],
    [Damage a spot], [#key[Scratch], #key[Burn] or #key[Destroy], then rub],
    [See the bits of a dot], [#key[Look closer], then tap],
    [Use your own photo], [#key[Use my own photo]])
], [
  #th[In the model folder]
  #table-style(columns: (auto, 1fr),
    th[Type], th[To],
    [`cargo run --bin build_ui`], [build the pages],
    [`cargo test`], [run the quick tests],
    [`cargo run --release --bin exhaustive_rm15`], [try every pattern])
  #th[The three sizes]
  #table-style(columns: (auto, auto, 1fr),
    th[Code], th[Bits], th[Always repairs],
    [RM(1,3)], [4 to 8], [1 flip],
    [RM(1,5)], [6 to 32], [7 flips],
    [RM(1,7)], [8 to 128], [31 flips, or 95 with 3 copies])
]))

= Words

#wide(block(height: 68mm, columns(2, gutter: 9mm, {
  set par(leading: 0.55em, spacing: 0.85em)
  let w(t, d) = block(breakable: false, [#text(font: head, weight: "bold", size: 8.8pt, fill: oxide, t) #h(1mm) #d])
  w[Bit][A single 0 or 1.]
  w[Butterfly][Two numbers a and b become a + b and a − b.]
  w[Clock, tick][The signal that starts every step of a chip.]
  w[Code word][The longer row of bits that stands for one message. Also called a pattern in this book.]
  w[Corner][One bad mix of temperature, voltage and manufacturing. Timing must work in all of them.]
  w[Decoder][The part that turns received bits back into a message.]
  w[Distance][The number of places in which two words differ.]
  w[Flip][A 0 that arrives as a 1, or the other way round.]
  w[Hadamard transform][The quick way to get all scores with butterflies only.]
  w[HQC][Hamming Quasi-Cyclic, a key exchange meant to hold against quantum computers.]
  w[Layout][The drawing a chip factory needs.]
  w[Parity][Whether the number of 1s is odd or even.]
  w[PQC][Post-quantum cryptography: methods for ordinary computers that should hold against quantum ones.]
  w[Rattle][A research language that looks like Rust and refuses to build a program whose promises are not proved.]
  w[RM(1,m)][First-order Reed-Muller code: m + 1 bits sent as 2#super[m].]
  w[Score][Places that agree minus places that differ.]
  w[SystemVerilog][A language for describing circuits.]
  w[WebAssembly][A form of program that browsers can run at close to full speed.]
})))

#back-cover
