// Draws the page and handles input. All coding maths is in model/src/lib.rs;
// this file asks the Rust model (rm.ui_...) for every number it shows.
"use strict";

const $ = (id) => document.getElementById(id);
const bit = (word, i) => (word >> i) & 1;
const bits4 = (m) => m.toString(2).padStart(4, "0");
const signed = (v) => (v > 0 ? "+" + v : v < 0 ? "\u2212" + -v : "0");
const plural = (n, word) => `${n} ${word}${n === 1 ? "" : "s"}`;

const LAST = 12; // 3 stages of 4 butterflies
let rm; // the Rust functions

// Everything the page shows follows from these three numbers.
// The address bar can set them: #m=1011&e=00100000&s=12 (e has position 0 on the left)
const state = { message: 0b1011, error: 0b00000100, step: LAST };

function readAddress() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (/^[01]{4}$/.test(p.get("m"))) state.message = parseInt(p.get("m"), 2);
  if (/^[01]{8}$/.test(p.get("e")))
    state.error = [...p.get("e")].reduce((w, c, i) => w | (Number(c) << i), 0);
  if (/^\d+$/.test(p.get("s"))) state.step = Math.min(LAST, Number(p.get("s")));
}

// ---- Built once -----------------------------------------------------------

function build() {
  for (let k = 0; k < 4; k++) {
    const b = document.createElement("button");
    b.type = "button";
    b.innerHTML = `<small>m${k}</small><b></b>`;
    b.onclick = () => { state.message ^= 8 >> k; draw(); };
    $("message").append(b);
  }

  for (let i = 0; i < 8; i++) {
    for (const row of ["position", "binary", "parity", "sent", "received"]) {
      $("row-" + row).insertCell();
    }
    const b = document.createElement("button");
    b.type = "button";
    b.onclick = () => { state.error ^= 1 << i; draw(); };
    $("row-position").cells[i + 1].textContent = i;
    $("row-received").cells[i + 1].append(b);

    const tr = $("entries").tBodies[0].insertRow();
    for (let c = 0; c < 5; c++) tr.insertCell();
    tr.cells[2].innerHTML = '<div class="bar"><i></i></div>';
  }

  for (const b of document.querySelectorAll("[data-noise]")) {
    b.onclick = () => { state.error = randomError(Number(b.dataset.noise)); draw(); };
  }
  const goto = (s) => { state.step = Math.max(0, Math.min(LAST, s)); draw(); };
  $("restart").onclick = () => goto(0);
  $("back").onclick = () => goto(state.step - 1);
  $("next").onclick = () => goto(state.step + 1);
  $("finish").onclick = () => goto(LAST);
  $("step").oninput = (e) => goto(Number(e.target.value));
}

function randomError(count) {
  const positions = [0, 1, 2, 3, 4, 5, 6, 7];
  let error = 0;
  while (count-- > 0) {
    const [i] = positions.splice(Math.floor(Math.random() * positions.length), 1);
    error |= 1 << i;
  }
  return error;
}

// ---- Redrawn after every change --------------------------------------------

function draw() {
  const sent = rm.ui_encode(state.message);
  const received = sent ^ state.error;
  drawMessage();
  drawWord(sent, received);
  drawGraph(received);
  drawStep(received);
  const done = state.step === LAST;
  $("not-ready").hidden = done;
  $("decision").hidden = !done;
  if (done) drawDecision(sent, received);
}

function drawMessage() {
  [...$("message").children].forEach((b, k) => {
    const v = bit(state.message, 3 - k);
    b.setAttribute("aria-pressed", v === 1);
    b.querySelector("b").textContent = v;
  });
}

function drawWord(sent, received) {
  const rest = state.message & 7;
  for (let i = 0; i < 8; i++) {
    // Underline the position bits that m1 m2 m3 pick.
    $("row-binary").cells[i + 1].innerHTML = [2, 1, 0]
      .map((b) => (bit(rest, b) ? `<u>${bit(i, b)}</u>` : bit(i, b))).join("");
    $("row-parity").cells[i + 1].textContent = rm.ui_parity(i & rest);
    $("row-sent").cells[i + 1].textContent = bit(sent, i);
    const b = $("row-received").cells[i + 1].firstChild;
    const flipped = bit(state.error, i) === 1;
    b.textContent = bit(received, i);
    b.className = flipped ? "flipped" : "";
    b.setAttribute("aria-pressed", flipped);
    b.setAttribute("aria-label", `position ${i}, received ${bit(received, i)}${flipped ? ", flipped" : ""}`);
  }
  $("error-count").textContent = plural(rm.ui_distance(sent, received), "error");
}

// Which butterfly fills in this number, counting from 1.
function madeBy(column, position) {
  for (let k = 0; k < 4; k++) {
    const stage = column - 1;
    if (rm.ui_pair_top(stage, k) === position || rm.ui_pair_bottom(stage, k) === position)
      return stage * 4 + k + 1;
  }
}

function drawGraph(received) {
  const x = (column) => 60 + column * 112;
  const y = (position) => 48 + position * 42;
  const peak = rm.ui_peak(received);
  let lines = "", nodes = "";

  for (let stage = 0; stage < 3; stage++) {
    for (let k = 0; k < 4; k++) {
      const n = stage * 4 + k + 1;
      const cls = n === state.step ? "now" : n > state.step ? "todo" : "";
      const top = rm.ui_pair_top(stage, k), bottom = rm.ui_pair_bottom(stage, k);
      const line = (from, to, extra) =>
        `<line class="${cls} ${extra}" x1="${x(stage) + 19}" y1="${y(from)}" x2="${x(stage + 1) - 19}" y2="${y(to)}"/>`;
      lines += line(top, top, "") + line(bottom, top, "") + line(top, bottom, "") + line(bottom, bottom, "minus");
    }
  }
  const heads = ["signs", "pairs 1 apart", "2 apart", "4 apart"];
  for (let c = 0; c < 4; c++) {
    nodes += `<text class="head" x="${x(c)}" y="14">${heads[c]}</text>`;
    for (let i = 0; i < 8; i++) {
      const n = c === 0 ? 0 : madeBy(c, i);
      if (n > state.step) {
        nodes += `<text class="todo" x="${x(c)}" y="${y(i)}">\u00b7</text>`;
        continue;
      }
      const isPeak = c === 3 && state.step === LAST && i === peak;
      const cls = (n > 0 && n === state.step ? "now " : "") + (isPeak ? "peak" : "");
      nodes += `<rect class="${cls}" x="${x(c) - 17}" y="${y(i) - 12}" width="34" height="24"/>` +
        `<text data-column="${c}" data-position="${i}" x="${x(c)}" y="${y(i)}">${signed(rm.ui_value(received, c, i))}</text>`;
    }
  }
  for (let i = 0; i < 8; i++) nodes += `<text class="head" x="16" y="${y(i)}">${i}</text>`;
  $("graph").innerHTML = lines + nodes;
}

function drawStep(received) {
  const s = state.step;
  $("step").value = s;
  $("step").setAttribute("aria-valuetext", `${s} of ${LAST}`);
  $("restart").disabled = $("back").disabled = s === 0;
  $("next").disabled = $("finish").disabled = s === LAST;
  if (s === 0) {
    $("step-title").textContent = "Step 0: signs only";
    $("step-sums").textContent = "The received bits are on the left as +1 and \u22121. Press Next for the first butterfly.";
    return;
  }
  const stage = Math.floor((s - 1) / 4), k = (s - 1) % 4;
  const top = rm.ui_pair_top(stage, k), bottom = rm.ui_pair_bottom(stage, k);
  const v = (c, i) => signed(rm.ui_value(received, c, i));
  const a = v(stage, top), b = v(stage, bottom);
  const wrap = (t) => (t.startsWith("\u2212") || t.startsWith("+") ? `(${t})` : t);
  $("step-title").textContent = `Butterfly ${s} of ${LAST}: positions ${top} and ${bottom}`;
  $("step-sums").textContent =
    `a + b = ${a} + ${wrap(b)} = ${v(stage + 1, top)}, goes to ${top}\n` +
    `a \u2212 b = ${a} \u2212 ${wrap(b)} = ${v(stage + 1, bottom)}, goes to ${bottom}`;
}

function drawDecision(sent, received) {
  const peak = rm.ui_peak(received), tied = rm.ui_tied(received);
  const decoded = rm.ui_decode(received);
  const errors = rm.ui_distance(sent, received);
  const tiedMessages = [];

  for (let i = 0; i < 8; i++) {
    const tr = $("entries").tBodies[0].rows[i];
    const value = rm.ui_value(received, 3, i);
    const message = rm.ui_message_for_entry(received, i);
    const isTied = bit(tied, i) === 1;
    if (isTied) tiedMessages.push(bits4(message));
    tr.className = i === peak ? "picked" : isTied ? "tied" : "";
    tr.cells[0].textContent = `${i} (${i.toString(2).padStart(3, "0")})`;
    tr.cells[1].textContent = signed(value);
    const bar = tr.querySelector("i"), width = (Math.abs(value) / 8) * 50;
    bar.style.width = width + "%";
    bar.style.left = (value < 0 ? 50 - width : 50) + "%";
    tr.cells[3].textContent = bits4(message);
    tr.cells[4].textContent = rm.ui_distance(rm.ui_encode(message), received);
  }

  const right = decoded === state.message, tie = tiedMessages.length > 1;
  const value = rm.ui_value(received, 3, peak);
  $("verdict").className = right && !tie ? "" : "bad";
  $("verdict-line").textContent =
    `Decoded ${bits4(decoded)}, sent ${bits4(state.message)}: ` +
    (tie ? (right ? "right, but only by luck" : "wrong guess") : right ? "correct" : "wrong, with no warning");

  let why = `Entry ${peak} gives m1 m2 m3 = ${peak.toString(2).padStart(3, "0")}. ` +
    `Its value ${signed(value)} is ${value < 0 ? "negative, so m0 = 1" : "positive, so m0 = 0"}. `;
  if (tie) {
    why += `But ${tiedMessages.length} entries tie: messages ${tiedMessages.join(", ")} all fit equally well. ` +
      "The rule is to take the smallest entry number, the same rule HQC uses. The decoder cannot know if that is right.";
  } else if (right && errors > 0) {
    why += "No other codeword is this close to what arrived, so the error is fixed.";
  } else if (!right) {
    why += `With ${errors} errors the word landed nearer to a different codeword. The winner is clear, but it is not what was sent.`;
  }
  $("verdict-why").textContent = why;
}

// ---- Start -----------------------------------------------------------------

if (typeof MODEL_WASM === "undefined") {
  $("load-error").hidden = false;
} else {
  const bytes = Uint8Array.from(atob(MODEL_WASM), (c) => c.charCodeAt(0));
  WebAssembly.instantiate(bytes).then(({ instance }) => {
    rm = instance.exports;
    readAddress();
    build();
    draw();
    $("sheet").hidden = false;
    addEventListener("hashchange", () => { readAddress(); draw(); });
  });
}
