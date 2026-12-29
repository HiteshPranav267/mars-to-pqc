// Front and back cover. Every dot of Mars is a 6-bit number that went through the Rust channel: the
// first lines with the code, the ragged ones without it. The rest has not arrived yet.
#import "style.typ": *

#let dots(d, columns, pitch, good: 1000) = {
  for (i, level) in d.enumerate() {
    if level > 3 {
      let row = calc.quo(i, columns)
      let size = pitch * 0.62 * calc.sqrt(level / 63)
      let colour = if row >= good and calc.rem(i * 7 + row, 5) < 2 { bone } else if level > 50 { rgb("#e58a5c") } else { rgb("#c4502a") }
      place(dx: calc.rem(i, columns) * pitch - size, dy: row * pitch - size, circle(radius: size, fill: colour))
    }
  }
}

// Mariner, seen from the side: body with one camera eye, dish, four solar panels.
#let panel(dx, dy, turn) = place(dx: dx, dy: dy, rotate(turn, origin: start + horizon, box(width: 21mm, height: 8mm, fill: rgb("#2d2620"), stroke: 0.9pt + bone, {
  for k in range(1, 6) { place(dx: k * 3.5mm, line(angle: 90deg, length: 8mm, stroke: 0.5pt + bone)) }
  place(dy: 4mm, line(length: 21mm, stroke: 0.5pt + bone))
})))
#let craft(mood) = box(width: 60mm, height: 44mm, {
  panel(35mm, 9mm, -24deg)
  panel(36mm, 23mm, 14deg)
  panel(1mm, 1mm, 24deg)
  panel(0mm, 28mm, -14deg)
  // dish, pointing home
  place(dx: 25mm, dy: -1mm, line(start: (0mm, 14mm), end: (-3mm, 4mm), stroke: 1.6pt + bone))
  place(dx: 14mm, dy: -4mm, rotate(-18deg, curve(fill: bone, stroke: none, curve.move((0mm, 0mm)),
    curve.cubic((2mm, 9mm), (14mm, 9mm), (16mm, 0mm)), curve.close(mode: "straight"))))
  place(dx: 20.4mm, dy: -5mm, line(start: (0mm, 0mm), end: (-1.6mm, -4mm), stroke: 1pt + bone))
  place(dx: 17.5mm, dy: -10.5mm, circle(radius: 1.1mm, fill: lamp))
  // body
  place(dx: 19mm, dy: 11mm, box(width: 19mm, height: 19mm, fill: bone, radius: 1.5mm))
  place(dx: 19mm, dy: 25.5mm, box(width: 19mm, height: 2mm, fill: oxide))
  // the camera is its eye
  place(dx: 23mm, dy: 13.2mm, circle(radius: 5.4mm, fill: ink))
  place(dx: 24.6mm, dy: 14.8mm, circle(radius: 3.8mm, fill: rgb("#f7f2e7")))
  place(dx: 28.3mm, dy: 17mm, circle(radius: 1.9mm, fill: ink))
  place(dx: 30.1mm, dy: 17.4mm, circle(radius: 0.6mm, fill: bone))
  if mood == "worried" { place(dx: 23mm, dy: 11.4mm, line(start: (0mm, 1.6mm), end: (8mm, 0mm), stroke: 1.4pt + ink)) }
})

#let front-cover = page(margin: 0mm, fill: ink, footer: none, {
  let p = 240mm / 142
  let f = data.front
  let all = calc.quo(f.dots.len(), f.columns)
  dots(f.dots, f.columns, p, good: f.good)
  // the line that is being received
  place(dy: all * p + 0.4mm, rect(width: 240mm, height: 1.1mm, fill: lamp))
  // title
  place(dx: 14mm, dy: 14mm, { set par(leading: 0.24em)
    text(font: head, weight: "bold", size: 58pt, fill: bone)[Mars\ to PQC] })
  place(dx: 14.6mm, dy: 61mm, { set par(leading: 0.5em)
    text(font: head, weight: "bold", size: 12.5pt, fill: lamp)[Getting a message home\ through static] })
  place(dx: 26mm, dy: 84mm, rotate(-8deg, craft("worried")))
  // telemetry
  place(dx: 14.6mm, dy: all * p + 7mm, { set par(leading: 0.5em)
    set text(font: wire, weight: "bold", size: 11.5pt, fill: bone)
    grid(columns: (25mm, auto), row-gutter: 2.9mm,
      [LINE 058], [RECEIVED.],
      [LINE 065], [RECEIVED, MOSTLY.],
      [LINE 072], [IS THIS MARS OR BURNT TOAST?],
      text(fill: lamp)[GROUND], text(fill: lamp)[PLEASE REPEAT.],
      text(fill: lamp)[MARINER], text(fill: lamp)[I SENT 32 BITS. YOU ONLY NEEDED 6.]) })
  place(bottom + end, dx: -14mm, dy: -11.5mm, align(end, { set par(leading: 0.5em)
    text(font: head, weight: "bold", size: 12.5pt, fill: bone)[Logbook and\ User Manual]
    v(1.2mm)
    text(font: body-font, size: 10.5pt, fill: bone)[Hitesh Pranav Reddy] }))
})

#let back-cover = page(margin: 0mm, fill: steel, footer: none, {
  place(dx: 134mm, dy: 26mm, circle(radius: 46mm, fill: ink))
  place(dx: 135.5mm, dy: 27.5mm, dots(data.back.dots, 60, 1.51mm))
  place(dx: 128mm, dy: 104mm, rotate(9deg, scale(72%, reflow: true, craft("happy"))))
  place(dx: 16mm, dy: 24mm, block(width: 104mm, { set par(leading: 0.36em)
    text(font: head, weight: "bold", size: 25pt, fill: bone)[It arrived broken.\ Nobody had to\ send it again.] }))
  place(dx: 16mm, dy: 68mm, block(width: 100mm, { set text(fill: bone, size: 11pt); set par(leading: 0.68em)
    [In 1971 a small code brought data home from Mars through static. Today a bigger version of it sits inside HQC, made
    to protect secret keys against quantum computers.

    This book shows how it works, lets you break it yourself, and follows it from a page of Rust down to the
    layout of a chip.] }))
  place(bottom + start, dx: 16mm, dy: -15mm, { set text(fill: bone)
    text(font: head, weight: "bold", size: 15pt)[Mars to PQC]
    linebreak()
    text(size: 9.5pt)[hiteshpranav267.github.io/mars-to-pqc] })
  place(bottom + end, dx: -16mm, dy: -15mm, text(font: wire, weight: "bold", size: 10pt, fill: lamp)[END OF TRANSMISSION])
})
