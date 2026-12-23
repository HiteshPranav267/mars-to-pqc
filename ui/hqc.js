// The HQC page: RM(1,7) with repeated codewords. The maths is in model/src/rm17.rs.
"use strict";

const OFFICIAL_BLOCKS = 46;
const FIRST_BLOCK = 3; // counted from 0. One of its copies fails on its own, which is worth seeing first
// block is a number while official test data is shown, otherwise null
const state = { byte: 0xcb, copies: 3, rate: 30, seed: 1, block: 0 };

const hex = (b) => "0x" + b.toString(16).padStart(2, "0");

function ownNoise() {
  state.block = null;
  rm.ui17_send(state.byte, state.copies, state.rate / 100, state.seed);
  draw();
}

function officialBlock(block) {
  state.block = block;
  state.byte = rm.ui17_official(block);
  state.copies = 3;
  draw();
}

function build() {
  for (let k = 0; k < 8; k++) {
    $("message").append(messageButton(k, () => { state.byte ^= 128 >> k; ownNoise(); }));
  }
  $("rate").oninput = (e) => { state.rate = Number(e.target.value); ownNoise(); };
  for (const r of document.querySelectorAll("[name=copies]")) {
    r.onchange = () => { state.copies = Number(r.value); ownNoise(); };
  }
  $("new-noise").onclick = () => { state.seed = Math.floor(Math.random() * 1e9); ownNoise(); };
  $("official").onclick = () =>
    officialBlock(state.block === null ? 0 : (state.block + 1) % OFFICIAL_BLOCKS);
}

function draw() {
  [...$("message").children].forEach((b, k) => showMessageButton(b, bit(state.byte, 7 - k)));
  $("rate").value = state.rate;
  $("rate-text").textContent = state.block === null ? state.rate + "%" : "set by the test data";
  for (const r of document.querySelectorAll("[name=copies]")) r.checked = Number(r.value) === state.copies;
  $("source").textContent = state.block === null
    ? `Your byte ${hex(state.byte)} with random noise.`
    : `Block ${state.block + 1} of ${OFFICIAL_BLOCKS} from the official HQC-1 test file. The byte sent was ${hex(state.byte)}.`;
  drawCopies();
  drawScores();
}

function drawCopies() {
  let out = "";
  for (let c = 0; c < rm.ui17_copies(); c++) {
    let cells = "";
    for (let i = 0; i < 128; i++) {
      const x = (i % 64) * 10, y = Math.floor(i / 64) * 14;
      cells += `<rect class="${rm.ui17_bit(c, i) ? "one" : "zero"}" x="${x}" y="${y}" width="9" height="9"/>`;
      if (rm.ui17_flipped(c, i)) cells += `<rect class="wrong" x="${x}" y="${y + 10}" width="9" height="2.5"/>`;
    }
    const errors = rm.ui17_errors(c), alone = rm.ui17_decode_one(c);
    out += `<p>Copy ${c + 1}: ${errors} of 128 bits flipped. On its own it decodes to ${hex(alone)}, ` +
      `${alone === state.byte ? "correct" : "<b class=\"bad\">wrong</b>"}.</p>` +
      `<svg class="copy" viewBox="0 0 640 28" role="img" aria-label="Bits of copy ${c + 1}">${cells}</svg>`;
  }
  $("copies").innerHTML = out;
}

function drawScores() {
  const scores = Array.from({ length: 128 }, (_, i) => rm.ui17_score(i));
  const full = 128 * rm.ui17_copies();
  const decoded = rm.ui17_decode(), peak = decoded & 127;
  const best = Math.abs(scores[peak]);
  const ties = scores.filter((s) => Math.abs(s) === best).length;
  const x = (i) => 40 + i * 4.85, y = (s) => 115 - (s / full) * 100;
  let out = "";
  for (const s of [full, full / 2, 0, -full / 2, -full]) {
    out += `<line class="grid" x1="36" x2="658" y1="${y(s)}" y2="${y(s)}"/><text class="axis" x="0" y="${y(s)}">${signed(s)}</text>`;
  }
  scores.forEach((s, i) => {
    const cls = i === peak ? "peak" : Math.abs(s) === best ? "tie" : "";
    out += `<rect class="score ${cls}" x="${x(i) - 1.8}" width="3.6" y="${Math.min(y(s), y(0))}" height="${Math.abs(y(s) - y(0))}"/>`;
    if (i % 16 === 0) out += `<text class="head" x="${x(i)}" y="238">${i}</text>`;
  });
  $("scores").innerHTML = out;
  const next = Math.max(...scores.filter((_, i) => i !== peak).map(Math.abs));
  $("scores-text").textContent = `Largest score: ${signed(scores[peak])} at position ${peak}. Next largest size: ${next}.`;

  const right = decoded === state.byte;
  let errors = 0;
  for (let c = 0; c < rm.ui17_copies(); c++) errors += rm.ui17_errors(c);
  const safe = (64 * rm.ui17_copies() - 1) >> 1;
  $("verdict").className = right && ties === 1 ? "" : "bad";
  $("verdict-line").textContent = `Decoded ${hex(decoded)}, sent ${hex(state.byte)}: ` +
    (ties > 1 ? (right ? "right, but only by luck" : "wrong guess") : right ? "correct" : "wrong, with no warning");
  $("verdict-why").textContent =
    `${errors} of ${full} bits flipped (${Math.round(100 * errors / full)}%). Up to ${safe} errors are always fixed. ` +
    (errors <= safe ? "" : right ? "This is past the guarantee, but it still worked. "
      : "This is past the guarantee. ") +
    "In HQC a Reed-Solomon code cleans up the bytes that still come out wrong.";
}

loadModel(() => {
  build();
  officialBlock(FIRST_BLOCK);
});
