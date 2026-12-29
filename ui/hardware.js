// The hardware page. Register values come from model/src/hardware.rs, which
// tb/steps_tb.cpp compares with the real RTL after every clock.
"use strict";

// Clock on which each decoder gives its answer. tb/decoder_tb.cpp prints these.
const DONE = { parallel: 12, correlator: 33, butterfly: 113 };
const LAST = 113;
const STAGES = ["signs", "stage 1", "stage 2", "stage 3", "stage 4", "stage 5", "size and sign",
  "round 1", "round 2", "round 3", "round 4", "final"];

const state = { message: 0b101101, error: 0, clock: 0, timer: null };

const received = () => (rm.ui15_encode(state.message) ^ state.error) >>> 0;
const clamp = (v, low, high) => Math.min(high, Math.max(low, v));

function stop() {
  clearInterval(state.timer);
  state.timer = null;
  draw();
}

function goTo(clock) {
  state.clock = clamp(clock, 0, LAST);
  if (state.clock === LAST) stop();
  else draw();
}

function build() {
  for (let k = 0; k < 6; k++) {
    $("message").append(messageButton(k, () => { state.message ^= 32 >> k; draw(); }));
  }
  for (const b of document.querySelectorAll("[data-noise]")) {
    b.onclick = () => { state.error = randomErrors(Number(b.dataset.noise), 32); draw(); };
  }
  $("pipeline").innerHTML = STAGES.map((s) => `<li>${s}</li>`).join("");
  $("registers").innerHTML = Array.from({ length: 32 }, (_, i) =>
    `<div><small>${i}</small><b></b></div>`).join("");
  $("clock").oninput = (e) => {
    const clock = Number(e.target.value); // read it first: stop() redraws and puts the slider back
    stop();
    goTo(clock);
  };
  $("restart").onclick = () => { stop(); goTo(0); };
  $("back").onclick = () => { stop(); goTo(state.clock - 1); };
  $("next").onclick = () => { stop(); goTo(state.clock + 1); };
  $("play").onclick = () => {
    if (state.timer) return stop();
    if (state.clock === LAST) goTo(0);
    $("play").textContent = "Pause";
    state.timer = setInterval(() => goTo(state.clock + 1), 110);
  };
}

function drawLane(name) {
  const done = state.clock >= DONE[name];
  $(name + "-state").textContent = state.clock === 0 ? "at the start"
    : done ? `done at tick ${DONE[name]}, says ${binary(rm.ui15_decode(received()), 6)}` : "working";
  $(name + "-bar").style.width = 100 * Math.min(1, state.clock / DONE[name]) + "%";
  $(name + "-bar").className = done ? "done" : "";
}

function raceText(t) {
  if (t < DONE.parallel) return "";
  if (t < DONE.correlator) return "Parallel is done first. It has separate hardware for every step.";
  if (t < DONE.butterfly) return "Correlator is second, although it does more sums. It compares 32 bits at once.";
  return "All three agree. One butterfly does the fewest sums per tick and comes in last, and it is not the smallest either.";
}

function draw() {
  const word = received(), t = state.clock;
  [...$("message").children].forEach((b, k) => showMessageButton(b, bit(state.message, 5 - k)));
  $("error-count").textContent = plural(rm.ui15_distance(word, rm.ui15_encode(state.message)), "flipped bit");
  if (!state.timer) $("play").textContent = t === 0 ? "Start the race" : t === LAST ? "Race again" : "Go on";
  $("clock").value = t;
  $("clock-text").textContent = `${t} of ${LAST}`;
  $("back").disabled = $("restart").disabled = t === 0;
  $("next").disabled = t === LAST;
  for (const name in DONE) drawLane(name);
  $("race-text").textContent = raceText(t);

  // Box n holds our word after clock n + 1. Words that entered later follow behind it.
  [...$("pipeline").children].forEach((li, n) => {
    li.className = n === t - 1 ? "ours" : n < t - 1 ? "others" : "";
  });
  drawCorrelator(word, t);
  drawButterfly(word, t);
}

function best(word, scanned) {
  const size = rm.uihw_best_size(word, scanned);
  return size === 0 ? "No score above 0 yet."
    : `Best so far: size ${size}, message ${binary(rm.uihw_best_message(word, scanned), 6)}.`;
}

function drawCorrelator(word, t) {
  const scanned = clamp(t - 1, 0, 32); // the first clock only takes the word in
  const now = scanned - 1;
  if (now < 0) {
    $("compare").innerHTML = "";
    $("compare-text").textContent = t === 0 ? "Nothing received yet." : "Word stored. The first comparison is next.";
    return;
  }
  const pattern = rm.ui15_encode(now);
  let out = "";
  for (let i = 0; i < 32; i++) {
    const same = bit(word, i) === bit(pattern, i);
    out += `<rect class="${bit(word, i) ? "one" : "zero"}" x="${i * 20}" y="0" width="18" height="14"/>` +
      `<rect class="${bit(pattern, i) ? "one" : "zero"}" x="${i * 20}" y="17" width="18" height="14"/>` +
      (same ? "" : `<rect class="wrong" x="${i * 20}" y="34" width="18" height="4"/>`);
  }
  $("compare").innerHTML = out;
  $("compare-text").textContent =
    `Received word on top, pattern ${now} below, red where they differ: ${rm.ui15_distance(word, pattern)} places, ` +
    `score ${signed(rm.ui15_score(word, now))}. ` +
    best(word, scanned);
}

function drawButterfly(word, t) {
  const done = clamp(t - 1, 0, 80), scanned = clamp(t - 81, 0, 32);
  const top = done > 0 && scanned === 0 ? rm.uihw_top(done - 1) : -1;
  const bottom = done > 0 && scanned === 0 ? rm.uihw_bottom(done - 1) : -1;
  [...$("registers").children].forEach((d, i) => {
    d.className = i === top || i === bottom || (scanned > 0 && i === scanned - 1) ? "now" : "";
    d.querySelector("b").textContent = t === 0 ? "" : signed(rm.uihw_register(word, done, i));
  });
  $("butterfly-text").textContent = t === 0 ? "Nothing received yet."
    : done === 0 ? "Signs loaded. The first butterfly is next."
    : scanned === 0 ? `Butterfly ${done} of 80 wrote positions ${top} and ${bottom}.`
    : `Looked at ${scanned} of 32 scores. ` + best(word, scanned);
}

loadModel(() => {
  build();
  state.error = randomErrors(7, 32);
  draw();
});
