// The photo page. The channel and the codes are in model/src/photo.rs.
"use strict";

const PLAIN = 0, REPEAT5 = 1, REED_MULLER = 2;
const MAX_WIDTH = 320; // bigger pictures are shrunk to this
// #rate=10&seed=1971
const state = { rate: 10, seed: 1971, width: 0 };

function readAddress() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (p.has("rate")) state.rate = Math.min(30, Math.max(0, Number(p.get("rate")) || 0));
  if (/^\d{1,9}$/.test(p.get("seed"))) state.seed = Number(p.get("seed"));
}

// Copies grey levels 0-63 from WebAssembly memory onto a canvas.
function paint(canvas, address) {
  const count = rm.ui_photo_pixels();
  const grey = new Uint8Array(rm.memory.buffer, address, count);
  canvas.width = state.width;
  canvas.height = count / state.width;
  const image = new ImageData(canvas.width, canvas.height);
  for (let i = 0; i < count; i++) {
    image.data.fill(grey[i] * 255 / 63, i * 4, i * 4 + 3);
    image.data[i * 4 + 3] = 255;
  }
  canvas.getContext("2d").putImageData(image, 0, 0);
}

const percent = (n) => (100 * n / rm.ui_photo_pixels()).toFixed(2) + "%";

function show(id, scheme, rate, note) {
  const wrong = rm.ui_photo_send(scheme, rate, state.seed);
  paint($(id), rm.ui_photo_received());
  $(id).parentElement.querySelector("figcaption span").textContent =
    `${wrong.toLocaleString("en")} wrong pixels (${percent(wrong)})${note || ""}`;
  $(id).setAttribute("role", "img");
  $(id).setAttribute("aria-label", `Received picture with ${percent(wrong)} of pixels wrong`);
  return wrong;
}

function draw() {
  const rate = state.rate / 100;
  const equal = rm.ui_photo_equal_energy_rate(rate);
  $("rate").value = state.rate;
  $("rate-text").textContent = state.rate + "%";
  show("plain", PLAIN, rate);
  const coded = show("reed-muller", REED_MULLER, rate);
  const strong = show("equal", PLAIN, equal, `. ${(equal * 100).toFixed(3)}% of its bits flip`);
  show("repeat", REPEAT5, rate);
  paint($("original"), rm.ui_photo_original());
  $("original").parentElement.querySelector("figcaption span").textContent =
    `${rm.ui_photo_pixels().toLocaleString("en")} pixels, 64 grey levels`;
  $("fair-text").textContent = coded < strong
    ? `At this noise level the code still wins: ${percent(coded)} wrong pixels against ${percent(strong)} for the same energy. The gap is much smaller than in part 2.`
    : coded === strong
      ? "At this noise level both spend the same energy and do equally well."
      : `At this noise level the code loses: ${percent(coded)} wrong pixels against ${percent(strong)} for the same energy.`;
}

async function loadOwn(file) {
  try {
    const bitmap = await createImageBitmap(file);
    const scale = Math.min(1, MAX_WIDTH / Math.max(bitmap.width, bitmap.height));
    const w = Math.max(1, Math.round(bitmap.width * scale)), h = Math.max(1, Math.round(bitmap.height * scale));
    const canvas = Object.assign(document.createElement("canvas"), { width: w, height: h });
    const context = canvas.getContext("2d");
    context.fillStyle = "#fff"; // transparent areas become white
    context.fillRect(0, 0, w, h);
    context.imageSmoothingQuality = "high";
    context.drawImage(bitmap, 0, 0, w, h);
    const rgba = context.getImageData(0, 0, w, h).data;
    const address = rm.ui_photo_rgba(w * h); // may grow the memory, so call it before making a view
    new Uint8Array(rm.memory.buffer, address, rgba.length).set(rgba);
    rm.ui_photo_use_rgba();
    state.width = w;
    $("file-note").textContent = `Using your picture at ${w} \u00d7 ${h}.`;
    $("built-in").hidden = false;
    draw();
  } catch {
    $("file-note").textContent = "That file could not be read as a picture. Try a JPEG or PNG.";
  }
}

loadModel(() => {
  readAddress();
  state.width = rm.ui_photo_built_in();
  $("rate").oninput = (e) => { state.rate = Number(e.target.value); draw(); };
  $("new-noise").onclick = () => { state.seed = Math.floor(Math.random() * 1e9); draw(); };
  $("file").onchange = (e) => { if (e.target.files[0]) loadOwn(e.target.files[0]); };
  $("built-in").onclick = () => {
    state.width = rm.ui_photo_built_in();
    $("file").value = "";
    $("file-note").textContent = "";
    $("built-in").hidden = true;
    draw();
  };
  draw();
  addEventListener("hashchange", () => { readAddress(); draw(); });
});
