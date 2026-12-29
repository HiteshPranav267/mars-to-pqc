// The fair test. The channel and the codes are in model/src/photo.rs.
"use strict";

const PLAIN = 0, REPEAT5 = 1, REED_MULLER = 2;
// #rate=10&seed=1971
const state = { rate: 10, seed: 1971, width: 0, bet: null };

function readAddress() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (p.has("rate")) state.rate = Math.min(30, Math.max(0, Number(p.get("rate")) || 0));
  if (/^\d{1,9}$/.test(p.get("seed"))) state.seed = Number(p.get("seed"));
}

function paint(canvas, address) {
  const image = greyImage(address, state.width);
  Object.assign(canvas, { width: image.width, height: image.height });
  canvas.getContext("2d").putImageData(image, 0, 0);
}

const percent = (n) => (100 * n / rm.ui_photo_pixels()).toFixed(2) + "%";

function show(id, scheme, rate, note) {
  const wrong = rm.ui_photo_send(scheme, rate, state.seed);
  paint($(id), rm.ui_photo_received());
  $(id).parentElement.querySelector("figcaption span").textContent =
    `${wrong.toLocaleString("en")} wrong dots (${percent(wrong)})${note || ""}`;
  $(id).setAttribute("role", "img");
  $(id).setAttribute("aria-label", `Received picture with ${percent(wrong)} of dots wrong`);
  return wrong;
}

function draw() {
  const rate = state.rate / 100;
  const equal = rm.ui_photo_equal_energy_rate(rate);
  $("rate").value = state.rate;
  $("rate-text").textContent = state.rate + "%";
  show("plain", PLAIN, rate);
  const coded = show("reed-muller", REED_MULLER, rate);
  const strong = show("equal", PLAIN, equal, `. Only ${(equal * 100).toFixed(3)}% of its bits flip`);
  show("repeat", REPEAT5, rate);
  paint($("original"), rm.ui_photo_original());
  $("original").parentElement.querySelector("figcaption span").textContent =
    `${rm.ui_photo_pixels().toLocaleString("en")} dots, 64 greys`;
  const winner = coded < strong ? "coded" : coded > strong ? "equal" : "";
  $("reed-muller").parentElement.className = winner === "coded" ? "winner" : "";
  $("equal").parentElement.className = winner === "equal" ? "winner" : "";
  $("h-result").textContent = (state.bet && winner ? (state.bet === winner ? "You were right. " : "Not this time. ") : "") +
    { coded: "The code wins", equal: "The strong bits win", "": "A draw" }[winner];
  $("fair-text").textContent = winner === "" ? "At this level of static both do equally well."
    : `${percent(Math.min(coded, strong))} wrong dots against ${percent(Math.max(coded, strong))}. ` +
      (winner === "coded" && coded > 0.2 * rm.ui_photo_pixels() ? "Still ahead, but neither photo is much use now."
        : winner === "coded" ? "A smaller win than on the first page, but a fair one. Now move the static and see if it lasts."
        : "Spread too thin, the weak coded bits flip more often than the code can repair.");
}

function reveal(bet) {
  state.bet = bet;
  for (const id of ["result", "more-ways", "more-own", "more-how"]) $(id).hidden = false;
  for (const b of $("bets").children) b.hidden = true;
  $("bets").textContent = bet === "coded" ? "Your bet: the code." : bet === "equal" ? "Your bet: the strong bits." : "No bet placed.";
  draw();
}

loadModel(() => {
  readAddress();
  state.width = rm.ui_photo_built_in();
  for (const b of document.querySelectorAll("[data-bet]")) b.onclick = () => reveal(b.dataset.bet);
  let waiting = false;
  $("rate").oninput = (e) => {
    state.rate = Number(e.target.value);
    if (waiting) return;
    waiting = true;
    requestAnimationFrame(() => { waiting = false; draw(); });
  };
  $("new-noise").onclick = () => { state.seed = Math.floor(Math.random() * 1e9); draw(); };
  $("file").onchange = async (e) => {
    if (!e.target.files[0]) return;
    try {
      state.width = await useOwnPicture(e.target.files[0]);
      $("file-note").textContent = `Using your photo at ${state.width} \u00d7 ${rm.ui_photo_pixels() / state.width} dots. It never leaves this computer.`;
      $("built-in").hidden = false;
      draw();
    } catch {
      $("file-note").textContent = "That file could not be read as a picture. Try a JPEG or PNG.";
    }
    e.target.value = "";
  };
  $("built-in").onclick = () => {
    state.width = rm.ui_photo_built_in();
    $("file-note").textContent = "It never leaves this computer.";
    $("built-in").hidden = true;
    draw();
  };
  if (location.hash) reveal(""); // a link with #rate= goes straight to the result
  addEventListener("hashchange", () => { readAddress(); draw(); });
});
