// Design of the Mars to PQC manual: a landscape logbook, 240 x 170 mm. Every chapter opens with the
// same strip of Mars, received a little better than the last time. pictures/ comes from the Rust
// program manual_pictures, figures/ from screenshots.py.

#let oxide = rgb("#a23a1c")
#let steel = rgb("#87371f")
#let ink = rgb("#17120e")
#let bone = rgb("#efe7d6")
#let page-bone = rgb("#f7f2e7")
#let shade = rgb("#dccfb5")
#let faded = rgb("#5d5042")
#let lamp = rgb("#ffcf4d")

#let head = "TeX Gyre Adventor"
#let body-font = "Latin Modern Mono Prop"
#let mono = "Latin Modern Mono"
#let wire = "TeX Gyre Cursor"

#let margin-left = 56mm // the margin column holds section titles and notes
#let margin-right = 18mm
#let margin-top = 14mm

#let data = json("pictures/data.json")
#let figures = json("figures/marks.json")

#let received(name, size, width) = image(
  read("pictures/" + name + ".rgb", encoding: none),
  format: (encoding: "rgb8", width: size.width, height: size.height),
  width: width, scaling: "pixelated")

// ---- Page foot: a frame counter, as on a roll of film
#let frame-counter = context {
  let n = counter(page).get().first()
  let text-n = if n < 10 { "0" + str(n) } else { str(n) }
  box(fill: ink, inset: (x: 2.2mm, y: 1.5mm), {
    set text(font: head, weight: "bold", size: 8pt, fill: bone)
    for _ in range(3) { box(width: 1.1mm, height: 1.6mm, fill: page-bone, radius: 0.3mm); h(0.8mm) }
    h(0.8mm); [Frame #text-n]; h(1.6mm)
    for _ in range(3) { box(width: 1.1mm, height: 1.6mm, fill: page-bone, radius: 0.3mm); h(0.8mm) }
  })
}
#let foot = context {
  set text(size: 8.5pt, fill: faded)
  let here-page = here().page()
  let chapters = query(heading.where(level: 1)).filter(h => h.location().page() <= here-page)
  move(dx: 14mm - margin-left, block(width: 100% + margin-left - 14mm, grid(columns: (auto, 1fr, auto), align: horizon,
    link(<contents>, [Contents]),
    align(center, if chapters.len() > 0 { chapters.last().body }),
    frame-counter)))
}

// ---- Pieces of paper
#let holes = tiling(size: (4mm, 4.4mm), place(dx: 1.2mm, dy: 1.4mm, circle(radius: 0.75mm, fill: page-bone)))
#let printout(it, size: 8.6pt) = block(width: 100%, fill: shade, above: 3.6mm, below: 4.2mm, breakable: false, {
  place(top + start, block(width: 4mm, height: 100%, fill: holes))
  place(top + end, block(width: 4mm, height: 100%, fill: holes))
  block(width: 100%, inset: (x: 7mm, y: 2.8mm), { set text(font: mono, size: size); set par(leading: 0.55em); it })
})
#let typed(it) = block(width: 100%, fill: ink, inset: (x: 4mm, y: 3mm), above: 3.6mm, below: 4.2mm, breakable: false, {
  set text(font: mono, weight: "bold", size: 9pt, fill: bone); set par(leading: 0.6em); it })
#let note(title, it) = block(width: 100%, stroke: (left: 1.6mm + oxide), inset: (left: 4mm, y: 1mm), above: 4mm, below: 4.5mm,
  breakable: false, [#text(font: head, weight: "bold", size: 9pt, fill: oxide, title) \ #it])
#let stamp(it, turn: -3deg) = rotate(turn, reflow: true, box(stroke: 1.5pt + oxide, inset: 0.7mm, box(stroke: 0.5pt + oxide, inset: (x: 2.4mm, y: 1.5mm),
  text(font: head, weight: "bold", size: 11pt, fill: oxide, it))))
// A note in the margin column, level with the text that follows it.
// `mid`: it stands between two paragraphs and not at the start of a section.
#let aside(it, dy: 0mm, mid: false) = block(height: 0pt, above: if mid { 1em } else { 0pt }, below: if mid { 1em } else { 0pt }, sticky: true,
  place(dx: 14mm - margin-left, dy: dy, block(width: margin-left - 22mm, { set text(size: 8.4pt, fill: faded); set par(leading: 0.5em); it })))
// The note at the start of a chapter. It hangs under the chapter number, beside the title.
#let opening-aside(it) = aside(dy: -9mm, it)
#let wide(it) = move(dx: 14mm - margin-left, block(width: 100% + margin-left - 14mm, it))
// A section title above a full-width picture, where the margin column is not free.
#let wide-title(it) = heading(level: 2, supplement: [wide], it)
#let key(it) = box(fill: shade, inset: (x: 1.2mm), outset: (y: 0.8mm), radius: 0.5mm, text(weight: "bold", size: 0.94em, it))

// ---- Numbered flags on pictures
#let flag(n) = box(baseline: 1.1mm, fill: ink, stroke: 0.7pt + bone, inset: 0pt, width: 5mm, height: 4.6mm, align(center + horizon,
  text(font: head, weight: "bold", size: 8.5pt, fill: lamp, str(n))))
#let shot(name, width: 100%) = layout(space => {
  let w = if type(width) == ratio { space.width * width } else { width }
  let f = figures.at(name)
  block(width: w, height: w * f.ratio, {
    place(image("figures/" + name + ".png", width: w))
    for (i, m) in f.marks.enumerate() {
      place(dx: w * m.at(0) - 2.5mm, dy: w * f.ratio * m.at(1) - 2.3mm, flag(i + 1))
    }
  })
})
#let legend(..items, columns: 1) = grid(columns: (5mm, 1fr) * columns, column-gutter: (2.4mm, 5mm), row-gutter: 2.6mm,
  ..items.pos().enumerate().map(((i, it)) => (flag(i + 1), it)).flatten())

#let table-style(..args) = {
  set text(size: 8.8pt)
  block(breakable: false, table(stroke: (x, y) => if y == 0 { (bottom: 1.2pt + ink) } else { (bottom: 0.4pt + shade.darken(15%)) },
    inset: (x: 1.8mm, y: 1.35mm), fill: none, ..args))
}
#let th(it) = text(font: head, weight: "bold", size: 8.4pt, it)

// ---- The book
#let strip-size = data.strip
#let opener(it) = {
  let n = counter(heading).get().first()
  let number = if it.numbering == none { none } else { numbering(it.numbering, n) }
  let index = query(heading.where(level: 1).before(here())).len()
  let s = data.strips.at(index - 1)
  pagebreak(weak: true)
  place(top + start, dx: -margin-left, dy: -margin-top, block(width: 240mm, height: 40mm, clip: true, {
    move(dy: -8mm, received("strip-" + str(index), strip-size, 240mm))
    place(bottom + start, dx: 14mm, box(width: 26mm, height: 26mm, fill: oxide, align(center + horizon,
      text(font: head, weight: "bold", size: 56pt, fill: bone, top-edge: "cap-height", bottom-edge: "baseline", number))))
    place(top + end, dy: 32mm, box(fill: ink, inset: (x: 3mm, y: 1.6mm), text(font: wire, weight: "bold", size: 8.5pt, fill: bone,
      if s.static == 0 [STATIC 0 IN 100. EVERY DOT RIGHT.] else [STATIC #s.static IN 100. WRONG DOTS #s.wrong IN 100.])))
  }))
  v(40mm - margin-top + 4mm)
  block(below: 4.5mm, text(font: head, weight: "bold", size: 23pt, fill: ink, it.body))
}

#let book(it) = {
  set document(title: "Mars to PQC: Logbook and User Manual", author: "Hitesh Pranav Reddy")
  set page(width: 240mm, height: 170mm, margin: (left: margin-left, right: margin-right, top: margin-top, bottom: 17mm), fill: page-bone,
    footer: foot, footer-descent: 4.5mm)
  set text(font: body-font, size: 9.8pt, fill: ink, lang: "en", region: "GB", hyphenate: false)
  set par(leading: 0.62em, spacing: 1em, justify: false)
  set heading(numbering: "1.1")
  show heading.where(level: 1): opener
  show heading.where(level: 2): h => if h.supplement == [half] { block(above: 0mm, below: 3mm, width: 100%, stroke: (top: 0.7pt + oxide),
    inset: (top: 2.6mm), text(font: head, weight: "bold", size: 11pt, fill: oxide, h.body)) } else if h.supplement == [wide] { block(above: 6.5mm, below: 3.4mm, sticky: true, width: 100%, {
    move(dx: 14mm - margin-left, block(width: 100% + margin-left - 14mm, stroke: (top: 0.7pt + oxide), inset: (top: 2.6mm),
      text(font: head, weight: "bold", size: 11pt, fill: oxide, h.body)))
  }) } else { block(above: 6.5mm, below: 0pt, height: 3.2mm, sticky: true, width: 100%, {
    place(dx: 14mm - margin-left, line(length: 100% + margin-left - 14mm, stroke: 0.7pt + oxide))
    place(dx: 14mm - margin-left, dy: 3.2mm, block(width: margin-left - 22mm, {
      set par(leading: 0.42em)
      text(font: head, weight: "bold", size: 11pt, fill: oxide, h.body)
    }))
  }) }
  show heading.where(level: 3): h => block(above: 4.5mm, below: 2.4mm, sticky: true, text(font: head, weight: "bold", size: 10pt, h.body))
  show link: l => if type(l.dest) == str { underline(offset: 1.6pt, stroke: 0.6pt + oxide, l) } else { l }
  show raw: set text(font: mono)
  show raw.where(block: false): r => text(size: 1.12em, r)
  set raw(theme: none)
  show raw.where(block: true, lang: "sh"): r => typed(r.text)
  show raw.where(block: true, lang: "txt"): r => printout(r.text)
  show raw.where(block: true, lang: "rust"): r => printout(
    grid(columns: (6mm, 1fr), row-gutter: 0.62em,
      ..r.lines.map(l => (text(fill: oxide, str(l.number)), l.body)).flatten()))
  set list(marker: box(width: 1.7mm, height: 1.7mm, fill: oxide), body-indent: 2.6mm, spacing: 0.75em)
  set enum(numbering: n => text(font: head, weight: "bold", fill: oxide, str(n)), body-indent: 2.6mm, spacing: 0.8em)
  it
}
