// The RM(1,5) page. The maths is in model/src/rm15.rs.
"use strict";

// #m=100011&e=32 bits, position 0 on the left
const state = { message: 0b101101, error: 0 };

function readAddress() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (/^[01]{6}$/.test(p.get("m"))) state.message = parseInt(p.get("m"), 2);
  if (/^[01]{32}$/.test(p.get("e")))
    state.error = [...p.get("e")].reduce((w, c, i) => (w | (Number(c) << i)) >>> 0, 0);
}

function setNoise(count) {
  state.error = randomPositions(count, 32).reduce((e, i) => (e | (1 << i)) >>> 0, 0);
}

function build() {
  for (let k = 0; k < 6; k++) {
    $("message").append(messageButton(k, () => { state.message ^= 32 >> k; draw(); }));
  }
  for (let i = 0; i < 32; i++) {
    const b = document.createElement("button");
    b.type = "button";
    b.onclick = () => { state.error = (state.error ^ (1 << i)) >>> 0; draw(); };
    $("word32").append(b);
  }
  for (const b of document.querySelectorAll("[data-noise]")) {
    b.onclick = () => { setNoise(Number(b.dataset.noise)); draw(); };
  }
}

function draw() {
  // JavaScript turns 32-bit results into signed numbers. >>> 0 makes them unsigned again.
  const sent = rm.ui15_encode(state.message) >>> 0;
  const received = (sent ^ state.error) >>> 0;
  const errors = rm.ui15_distance(sent, received);

  [...$("message").children].forEach((b, k) => showMessageButton(b, bit(state.message, 5 - k)));
  $("swatch").style.background = `rgb(${Array(3).fill(Math.round(state.message * 255 / 63))})`;
  $("level").textContent = `as a pixel: grey level ${state.message} of 63`;

  [...$("word32").children].forEach((b, i) => {
    const flipped = bit(state.error, i) === 1;
    b.textContent = bit(received, i);
    b.className = flipped ? "flipped" : "";
    b.setAttribute("aria-pressed", flipped);
    b.setAttribute("aria-label", `position ${i}, received ${bit(received, i)}${flipped ? ", flipped" : ""}`);
  });
  $("error-count").textContent = plural(errors, "error");
  drawScores(received, errors);
  drawPatterns();
}

function drawScores(received, errors) {
  const scores = Array.from({ length: 32 }, (_, i) => rm.ui15_score(received, i));
  const peak = rm.ui15_peak(received);
  const best = Math.abs(scores[peak]);
  const tied = scores.filter((s) => Math.abs(s) === best).length;
  const x = (i) => 38 + i * 19.4, y = (s) => 115 - s * 3.1;

  let out = "";
  for (const s of [32, 16, 0, -16, -32]) {
    out += `<line class="grid" x1="30" x2="658" y1="${y(s)}" y2="${y(s)}"/><text class="head" x="14" y="${y(s)}">${signed(s)}</text>`;
  }
  scores.forEach((s, i) => {
    const cls = i === peak ? "peak" : Math.abs(s) === best ? "tie" : "";
    out += `<rect class="score ${cls}" x="${x(i) - 6}" width="12" y="${Math.min(y(s), y(0))}" height="${Math.abs(y(s) - y(0))}"/>`;
    if (i % 2 === 0) out += `<text class="${i % 4 ? "minor" : "head"}" x="${x(i)}" y="238">${i}</text>`;
  });
  $("scores").innerHTML = out;
  const runnerUp = Math.max(...scores.filter((_, i) => i !== peak).map(Math.abs));
  $("scores-text").textContent = `Largest score: ${signed(scores[peak])} at position ${peak}. Next largest size: ${runnerUp}.`;

  const decoded = rm.ui15_decode(received);
  const right = decoded === state.message;
  $("verdict").className = right && tied === 1 ? "" : "bad";
  $("verdict-line").textContent = `Decoded ${binary(decoded, 6)}, sent ${binary(state.message, 6)}: ` +
    (tied > 1 ? (right ? "right, but only by luck" : "wrong guess") : right ? "correct" : "wrong, with no warning");
  $("verdict-why").textContent =
    `Position ${peak} is ${binary(peak, 5)}, which gives m1 to m5. The score is ` +
    `${scores[peak] < 0 ? "negative, so m0 = 1" : "positive, so m0 = 0"}. ` +
    (tied > 1 ? `But ${tied} scores tie, so this is a guess. The smallest position wins.`
      : errors <= 7 ? "With 7 errors or fewer the right score is at least 18 and every other is at most 14."
      : right ? "More than 7 errors is past the guarantee. It worked this time."
      : "More than 7 errors is past the guarantee, and another codeword was closer.");
}

function drawPatterns() {
  const rest = state.message & 31, size = 10;
  let out = `<rect class="chosen" x="0" y="${rest * size}" width="330" height="${size + 2}"/>`;
  for (let row = 0; row < 32; row++) {
    const word = rm.ui15_encode(row);
    for (let i = 0; i < 32; i++) {
      out += `<rect class="${bit(word, i) ? "one" : "zero"}" x="${5 + i * size}" y="${row * size + 1.5}" width="${size - 1}" height="${size - 1}"/>`;
    }
  }
  $("patterns").innerHTML = out;
}

loadModel(() => {
  readAddress();
  build();
  if (state.error === 0 && !location.hash) setNoise(7);
  draw();
  addEventListener("hashchange", () => { readAddress(); draw(); });
});
