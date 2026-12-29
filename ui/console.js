// The first page: receive a photo, repair it, damage it, open up a dot.
// Every bit, flip and repaired dot comes from the Rust model (model/src/photo.rs and rm15.rs).
"use strict";

const LAST_MISSION = 6;
const RECEIVE_MS = 4500; // how long the whole picture takes to arrive
const calm = matchMedia("(prefers-reduced-motion: reduce)");

const state = {
  width: 0, height: 0,
  rate: 10, seed: 1971,       // #rate=10&seed=1971 sets them
  view: "off", split: 50,     // split: the dividing line, in percent from the left
  tool: "look",
  rows: 0,                    // how many lines have arrived
  mission: 1, done: false, guide: true,
  step: 1,                    // which controls are on screen: those with data-step up to this
  dot: null,                  // { index, bare, coded }: a dot and which of its bits are flipped
  cursor: null,               // for the keyboard: { x, y }
};
let images = {};              // the received picture without and with the code, ready to draw
let slid = 0;                 // how far the dividing line has been moved, in percent

const total = () => state.width * state.height;
const inHundred = (n, of) => {
  const p = 100 * n / of;
  return n === 0 ? "none" : p < 0.1 ? "fewer than 1 in 1,000" : p < 1 ? "fewer than 1 in 100" : `${Math.round(p)} in every 100`;
};

// ---- Sending and drawing ---------------------------------------------------------------

function send(firstRow = 0, lastRow = state.height) {
  rm.ui_shot_noise(state.rate / 100, state.seed);
  rm.ui_shot_send(Math.max(0, firstRow) * state.width, Math.min(state.height, lastRow) * state.width);
  images = { off: greyImage(rm.ui_shot_picture(0), state.width), on: greyImage(rm.ui_shot_picture(1), state.width) };
  drawPhoto();
}

function drawPhoto() {
  const g = $("photo").getContext("2d");
  g.fillStyle = "#000";
  g.fillRect(0, 0, state.width, state.height);
  const cut = state.view === "off" ? state.width : state.view === "on" ? 0 : Math.round(state.width * state.split / 100);
  if (cut > 0) g.putImageData(images.off, 0, 0, 0, 0, cut, state.rows);
  if (cut < state.width) g.putImageData(images.on, 0, 0, cut, 0, state.width - cut, state.rows);
  if (state.rows > 0 && state.rows < state.height) {
    g.fillStyle = "#ffcf4d";
    g.fillRect(0, state.rows, state.width, 1);
  }
}

function drawReadout() {
  if (state.rows < state.height) return;
  const bare = rm.ui_shot_wrong(0), coded = rm.ui_shot_wrong(1), all = total();
  const n = (x) => x.toLocaleString("en");
  if (state.view === "half") {
    $("headline").textContent = `Wrong dots: ${n(bare)} without the code, ${n(coded)} with it.`;
    $("reason").textContent = "Both sides had the same amount of static. Drag the yellow line across.";
  } else if (state.view === "off") {
    $("headline").textContent = `${n(bare)} of ${n(all)} dots are wrong: ${inHundred(bare, all)}.`;
    $("reason").textContent = bare === 0
      ? "No static, no damage. Real radio links are never this kind."
      : "Each dot is a shade of grey, sent as 6 bits. One flipped bit is enough to make it wrong.";
  } else {
    $("headline").textContent = `${n(coded)} of ${n(all)} dots are wrong: ${inHundred(coded, all)}.`;
    $("reason").textContent = 100 * coded / all > 5
      ? "Too much static. Many dots now have more flipped bits than the code can repair."
      : "Now each dot travels as 32 bits instead of 6. If a few flip, the rest still show which dot was meant.";
  }
}

function drawControls() {
  const open = state.step > 1;
  $("console").classList.toggle("alone", !open);
  $("panel").hidden = !open;
  for (const e of document.querySelectorAll("[data-step]")) e.hidden = Number(e.dataset.step) > state.step;
  $("static").value = state.rate;
  $("static").setAttribute("aria-valuetext", `${state.rate} of 100 bits flipped`);
  $("static-text").textContent = `${state.rate} in 100`;
  document.querySelector(`[name=view][value=${state.view}]`).checked = true;
  document.querySelector(`[name=tool][value="${state.tool}"]`).checked = true;
  $("photo").className = state.tool === "look" ? "look" : "brush";
  $("photo").setAttribute("aria-label", "The received photo. Arrow keys move the marker, Enter " +
    (state.tool === "look" ? "opens the dot under it." : "damages the photo there."));
  $("tool-text").textContent = {
    look: "Tap a dot to see its bits.",
    20: "Rub the photo. 20 of every 100 bits flip there.",
    35: "Rub the photo. 35 of every 100 bits flip there.",
    50: "Rub the photo. Half of all bits flip there, so nothing of the message is left.",
  }[state.tool];
  $("clean").hidden = rm.ui_shot_damaged() === 0;
  const half = state.view === "half" && state.rows === state.height;
  $("divider").hidden = $("sides").hidden = !half;
  $("divider").style.left = state.split + "%";
  $("divider").setAttribute("aria-valuenow", Math.round(state.split));
}

function drawAll() {
  drawControls();
  drawPhoto();
  drawReadout();
  drawDot();
  checkMission();
}

// The picture arrives line by line.
function receive() {
  $("receive").hidden = true;
  $("printout").hidden = false;
  $("headline").textContent = "Receiving\u2026";
  $("reason").textContent = "One line at a time, from the top.";
  state.rows = 0;
  $("mark").hidden = true;
  drawControls();
  send();
  if (calm.matches) return arrived();
  const start = performance.now();
  const tick = (now) => {
    state.rows = Math.min(state.height, Math.floor(state.height * (now - start) / RECEIVE_MS));
    if (state.rows >= state.height) return arrived();
    drawPhoto();
    requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
}

function arrived() {
  state.rows = state.height;
  if (state.step === 1) state.step = state.guide ? 2 : 7;
  drawAll();
}

// ---- Touching the photo ----------------------------------------------------------------

function place(event) {
  const r = $("photo").getBoundingClientRect();
  return {
    x: Math.min(state.width - 1, Math.max(0, Math.floor((event.clientX - r.left) / r.width * state.width))),
    y: Math.min(state.height - 1, Math.max(0, Math.floor((event.clientY - r.top) / r.height * state.height))),
  };
}

function rub(from, to) {
  const radius = Math.max(2, Math.round(state.width / 40));
  const steps = Math.max(1, Math.ceil(Math.hypot(to.x - from.x, to.y - from.y) / (radius / 2)));
  for (let i = 0; i <= steps; i++) {
    const x = Math.round(from.x + (to.x - from.x) * i / steps), y = Math.round(from.y + (to.y - from.y) * i / steps);
    rm.ui_shot_damage(state.width, x, y, radius, Number(state.tool));
  }
  send(Math.min(from.y, to.y) - radius, Math.max(from.y, to.y) + radius + 1);
  drawReadout();
}

function openDot({ x, y }) {
  const index = y * state.width + x;
  state.dot = { index, bare: rm.ui_dot_flips(index, 0) >>> 0, coded: rm.ui_dot_flips(index, 1) >>> 0 };
  drawAll();
}

function buildPhoto() {
  const photo = $("photo");
  let last = null;
  const act = (at, from = at) => (state.tool === "look" ? openDot(at) : rub(from, at));
  photo.onpointerdown = (e) => {
    if (state.rows < state.height || e.button !== 0) return;
    if (state.tool === "look") return; // a tap is handled by onclick, so that a finger can still scroll the page
    photo.setPointerCapture(e.pointerId);
    last = place(e);
    act(last);
  };
  photo.onpointermove = (e) => {
    if (!last) return;
    const now = place(e);
    act(now, last);
    last = now;
  };
  photo.onpointerup = photo.onpointercancel = () => {
    if (!last) return;
    last = null;
    drawAll();
  };
  photo.onclick = (e) => {
    if (state.rows === state.height && state.tool === "look" && e.detail > 0) openDot(place(e));
  };
  photo.onkeydown = (e) => {
    if (state.rows < state.height) return;
    const c = state.cursor || { x: state.width >> 1, y: state.height >> 1 }, far = e.shiftKey ? 10 : 1;
    const move = { ArrowLeft: [-far, 0], ArrowRight: [far, 0], ArrowUp: [0, -far], ArrowDown: [0, far] }[e.key];
    if (move) {
      state.cursor = {
        x: Math.min(state.width - 1, Math.max(0, c.x + move[0])),
        y: Math.min(state.height - 1, Math.max(0, c.y + move[1])),
      };
      showMark(state.cursor);
    } else if (e.key === "Enter" || e.key === " ") {
      act(c);
      drawAll();
    } else return;
    e.preventDefault();
  };

  const divider = $("divider");
  const slide = (to) => {
    const next = Math.min(100, Math.max(0, to));
    slid += Math.abs(next - state.split);
    state.split = next;
    drawControls();
    drawPhoto();
    checkMission();
  };
  divider.onpointerdown = (e) => { divider.setPointerCapture(e.pointerId); e.preventDefault(); divider.focus(); };
  divider.onpointermove = (e) => {
    if (!divider.hasPointerCapture(e.pointerId)) return;
    const r = $("photo").getBoundingClientRect();
    slide(100 * (e.clientX - r.left) / r.width);
  };
  divider.onkeydown = (e) => {
    const by = { ArrowLeft: -5, ArrowDown: -5, ArrowRight: 5, ArrowUp: 5, Home: -100, End: 100 }[e.key];
    if (by) { slide(state.split + by); e.preventDefault(); }
  };
}

function showMark({ x, y }) {
  $("mark").hidden = false;
  $("mark").style.left = 100 * (x + 0.5) / state.width + "%";
  $("mark").style.top = 100 * (y + 0.5) / state.height + "%";
}

// ---- One dot ---------------------------------------------------------------------------

function flipBit(which, i) {
  state.dot[which] = (state.dot[which] ^ (1 << i)) >>> 0;
  drawDot();
}

function drawDot() {
  $("dot").hidden = !state.dot;
  if (!state.dot) return;
  const { index, bare, coded } = state.dot;
  const x = index % state.width, y = Math.floor(index / state.width);
  showMark({ x, y });
  const sent6 = rm.ui_dot_sent(index, 0), sent32 = rm.ui_dot_sent(index, 1) >>> 0;
  const got6 = sent6 ^ bare, word = (sent32 ^ coded) >>> 0, got32 = rm.ui15_decode(word);
  const flips6 = rm.ui15_distance(bare, 0), flips32 = rm.ui15_distance(coded, 0);
  $("dot-where").textContent = `Line ${y + 1}, dot ${x + 1}. Mariner sent grey number ${sent6} (0 is black, 63 is white).`;

  $("bare-grey").style.background = grey(got6);
  $("bare-text").textContent = got6 === sent6 ? `Received ${got6}. Right.` : `Received ${got6}. Wrong.`;
  showBits($("cells6"), got6, bare);
  $("bare-why").textContent = flips6 === 0 ? "None of the 6 bits flipped. Lucky."
    : `${plural(flips6, "bit")} flipped, and nothing here can show it.`;

  $("coded-grey").style.background = grey(got32);
  showBits($("cells32"), word, coded);
  const scores = Array.from({ length: 32 }, (_, i) => Math.abs(rm.ui15_score(word, i)));
  const peak = rm.ui15_peak(word);
  const best = (32 + scores[peak]) / 2, next = (32 + Math.max(...scores.filter((_, i) => i !== peak))) / 2;
  const right = got32 === sent6;
  $("coded-text").textContent = `Decoded ${got32}. ` + (right ? (best === next ? "Right, by luck." : "Right.") : "Wrong.");
  $("coded-why").textContent = `${plural(flips32, "bit")} of 32 flipped. The decoder compares what arrived with all 64 patterns ` +
    "and takes the one that fits best." +
    (best === next ? " Here two or more fit equally well, so it has to guess."
      : right ? "" : " Here so many bits flipped that a different pattern fits better.");
  const row = (name, places, cls) =>
    `<span>${name}</span><div><i class="${cls}" style="width:${100 * places / 32}%"></i></div><span>${places} of 32 places agree</span>`;
  $("match").innerHTML = row("Best fit", best, "best") + row("Second", next, "");
  $("dot-more").href = `mariner.html#m=${binary(sent6, 6)}&e=${[...Array(32).keys()].map((i) => bit(coded, i)).join("")}`;
}

// ---- The guide -------------------------------------------------------------------------

const MISSIONS = {
  2: {
    title: "Switch on the repair code",
    text: "The photo arrived, but static has ruined it. Set the repair code to On.",
    target: "control-repair",
    done: () => state.view === "on",
    result: () => `Wrong dots went from ${rm.ui_shot_wrong(0).toLocaleString("en")} to ${rm.ui_shot_wrong(1).toLocaleString("en")}. The code sent more bits, and the extra ones made the repair possible.`,
  },
  3: {
    title: "Find where it breaks",
    text: "Turn up the static until even the code gives up. Stop when more than 5 in every 100 dots are wrong.",
    target: "control-static",
    done: () => state.view === "on" && rm.ui_shot_wrong(1) > 0.05 * total(),
    result: () => `At ${state.rate} flipped bits in 100, many dots have more damage than the code can take. It always repairs 7 of 32, not more.`,
  },
  4: {
    title: "Put both side by side",
    text: "Set the repair code to Half, then drag the yellow line across the photo.",
    target: "control-repair",
    done: () => state.view === "half" && slid > 25,
    result: () => "Same photo, same static. The only difference is how it was sent.",
  },
  5: {
    title: "Damage it yourself",
    text: "Rub over the photo with Scratch. Then see which half took it better.",
    target: "control-touch",
    done: () => rm.ui_shot_damaged() > 0.01 * total(),
    result: () => {
      const n = rm.ui_shot_damaged();
      return `You hit ${n.toLocaleString("en")} dots. Without the code ${inHundred(rm.ui_shot_wrong_damaged(0), n)} of them are wrong, with it ${inHundred(rm.ui_shot_wrong_damaged(1), n)}.`;
    },
  },
  6: {
    title: "Open up one dot",
    text: "Choose Look closer and tap any dot. You will see the bits it travelled as.",
    target: "control-touch",
    done: () => state.tool === "look" && state.dot !== null,
    result: () => "Its bits are below the photo. Flip a few more and see when the decoder gets it wrong.",
  },
};

function openMission(n) {
  state.mission = n;
  state.done = false;
  state.step = Math.max(state.step, n);
  // Start each mission from a photo where it makes sense.
  if (n === 4) { slid = 0; state.rate = 10; send(); }
  if (n === 5) { state.view = "half"; state.tool = "20"; }
  if (n === 6) state.dot = null;
  drawAll();
}

function checkMission() {
  const m = MISSIONS[state.mission];
  $("guide").hidden = !state.guide || state.step < 2;
  document.querySelectorAll(".target").forEach((e) => e.classList.remove("target"));
  if (!state.guide || !m || state.step < 2) return;
  if (!state.done && state.rows === state.height && m.done()) state.done = true;
  $("guide-count").textContent = `Step ${state.mission - 1} of ${LAST_MISSION - 1}`;
  $("guide-title").textContent = m.title;
  $("guide-text").textContent = m.text;
  $("guide-text").hidden = state.done;
  $("guide-done").hidden = $("guide-next").hidden = !state.done;
  $("guide-done").textContent = state.done ? m.result() : "";
  $("guide-next").textContent = state.mission === LAST_MISSION ? "Finish and explore" : "Next";
  $("guide-skip").hidden = state.mission === LAST_MISSION && state.done;
  if (!state.done) $(m.target).classList.add("target");
}

function endGuide() {
  state.guide = false;
  state.step = 7;
  drawAll();
}

// ---- Start -----------------------------------------------------------------------------

function newPicture(width) {
  state.width = width;
  state.height = rm.ui_photo_pixels() / width;
  Object.assign($("photo"), { width, height: state.height });
  state.dot = state.cursor = null;
}

function readAddress() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (p.has("rate")) state.rate = Math.min(30, Math.max(0, Number(p.get("rate")) || 0));
  if (/^\d{1,9}$/.test(p.get("seed"))) state.seed = Number(p.get("seed"));
}

function build() {
  bitButtons($("cells6"), 6, (i) => flipBit("bare", i));
  bitButtons($("cells32"), 32, (i) => flipBit("coded", i));
  buildPhoto();
  $("receive").onclick = receive;
  for (const r of document.querySelectorAll("[name=view]")) r.onchange = () => { state.view = r.value; drawAll(); };
  for (const r of document.querySelectorAll("[name=tool]")) r.onchange = () => { state.tool = r.value; drawAll(); };
  let waiting = false;
  $("static").oninput = (e) => {
    state.rate = Number(e.target.value);
    $("static-text").textContent = `${state.rate} in 100`;
    if (waiting) return;
    waiting = true;
    requestAnimationFrame(() => { waiting = false; state.dot = null; $("mark").hidden = true; send(); drawAll(); });
  };
  $("clean").onclick = () => { rm.ui_shot_clear_damage(); state.dot = null; $("mark").hidden = true; send(); drawAll(); };
  $("again").onclick = () => { state.seed = Math.floor(Math.random() * 1e9); state.dot = null; drawDot(); receive(); };
  $("file").onchange = async (e) => {
    if (!e.target.files[0]) return;
    try {
      newPicture(await useOwnPicture(e.target.files[0]));
      $("file-note").textContent = `Sending your photo at ${state.width} \u00d7 ${state.height} dots. It never leaves this computer.`;
      $("built-in").hidden = false;
      drawDot();
      receive();
    } catch {
      $("file-note").textContent = "That file could not be read as a picture. Try a JPEG or PNG.";
    }
    e.target.value = "";
  };
  $("built-in").onclick = () => {
    newPicture(rm.ui_photo_built_in());
    $("file-note").textContent = "Your own photo never leaves this computer.";
    $("built-in").hidden = true;
    drawDot();
    receive();
  };
  $("guide-next").onclick = () => {
    if (state.mission === LAST_MISSION) return endGuide();
    openMission(state.mission + 1);
  };
  $("guide-skip").onclick = endGuide;
  $("guide-restart").onclick = () => {
    rm.ui_shot_clear_damage();
    Object.assign(state, { guide: true, view: "off", tool: "look", rate: 10, dot: null, step: 2 });
    $("mark").hidden = true;
    send();
    openMission(2);
  };
}

// Old links to the eight-bit page used to point here.
if (/(^|[#&])[mes]=/.test(location.hash)) location.replace("bits.html" + location.hash);

loadModel(() => {
  readAddress();
  newPicture(rm.ui_photo_built_in());
  state.mission = 2;
  build();
  send();
  drawAll();
});
