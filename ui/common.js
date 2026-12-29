// Shared by every page: loads the Rust model, explains words, and a few display helpers.
"use strict";

const $ = (id) => document.getElementById(id);
const bit = (word, i) => (word >>> i) & 1;
const binary = (value, width) => value.toString(2).padStart(width, "0");
const signed = (v) => (v > 0 ? "+" + v : v < 0 ? "\u2212" + -v : "0");
const plural = (n, word) => `${n.toLocaleString("en")} ${word}${n === 1 ? "" : "s"}`;
const grey = (level) => `rgb(${Array(3).fill(Math.round(level * 255 / 63))})`; // level 0-63

let rm; // the Rust functions, set before start() runs

// Picks `count` different positions out of `length` and returns them as a number with those bits set.
function randomErrors(count, length) {
  const left = Array.from({ length }, (_, i) => i);
  let word = 0;
  for (let n = 0; n < count; n++) word |= 1 << left.splice(Math.floor(Math.random() * left.length), 1)[0];
  return word >>> 0;
}

// Makes a labelled 0/1 button for message bit k.
function messageButton(k, onPress) {
  const b = document.createElement("button");
  b.type = "button";
  b.innerHTML = `<small>m${k}</small><b></b>`;
  b.onclick = onPress;
  return b;
}

function showMessageButton(b, value) {
  b.setAttribute("aria-pressed", value === 1);
  b.querySelector("b").textContent = value;
}

// Fills `box` with one button per bit. Pressing one calls onFlip(position).
function bitButtons(box, count, onFlip) {
  for (let i = 0; i < count; i++) {
    const b = document.createElement("button");
    b.type = "button";
    b.onclick = () => onFlip(i);
    box.append(b);
  }
}

function showBits(box, received, errors) {
  [...box.children].forEach((b, i) => {
    const flipped = bit(errors, i) === 1;
    b.textContent = bit(received, i);
    b.className = flipped ? "flipped" : "";
    b.setAttribute("aria-pressed", flipped);
    b.setAttribute("aria-label", `position ${i}, received ${bit(received, i)}${flipped ? ", flipped" : ""}`);
  });
}

// ---- Pictures ---------------------------------------------------------------------

const MAX_WIDTH = 320; // bigger pictures are shrunk to this

// Copies grey levels 0-63 from WebAssembly memory into a picture the browser can draw.
function greyImage(address, width) {
  const count = rm.ui_photo_pixels();
  const levels = new Uint8Array(rm.memory.buffer, address, count);
  const image = new ImageData(width, count / width);
  for (let i = 0; i < count; i++) {
    image.data.fill(levels[i] * 255 / 63, i * 4, i * 4 + 3);
    image.data[i * 4 + 3] = 255;
  }
  return image;
}

// Hands the user's own picture to the Rust model. Nothing leaves this computer.
async function useOwnPicture(file) {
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
  return w;
}

// ---- Words you can tap --------------------------------------------------------------

const WORDS = {
  bit: "A bit is a single 0 or 1, the smallest piece of information a radio can send.",
  flip: "The radio signal is so weak that static can push it the wrong way. A 0 is then read as a 1, or a 1 as a 0. The receiver gets no warning.",
  code: "Extra bits, chosen by a fixed rule. Every message gets its own long pattern of 0s and 1s, as different as possible from all the others. If a few bits are damaged, the pattern is still easy to recognise.",
  decoder: "The part of the receiver that looks at a damaged pattern and works out which message it was.",
  pattern: "The row of bits that stands for one message. In the Mariner 9 code there are 64 of them, 32 bits long. Any two differ in at least 16 places.",
  parity: "Count the 1s. If the count is odd the parity is 1, if it is even the parity is 0.",
  hadamard: "A quick way to compare the received bits with every pattern at once. It needs only additions and subtractions.",
  butterfly: "The smallest step of the transform: take two numbers, a and b, and replace them with a + b and a \u2212 b. Drawn as lines, it looks like a butterfly.",
  score: "The number of places that agree minus the number that differ. Far above zero means the pattern fits. Far below zero means its exact opposite fits.",
  energy: "Sending a bit costs radio energy. With the same energy you can send a few strong bits or many weak ones, and weak bits flip more often.",
  clock: "A chip works in steps, all started by one ticking signal called the clock. One tick is one step for every part of the chip.",
  hqc: "Hamming Quasi-Cyclic, a way for two computers to agree on a secret key. NIST, the American standards institute, selected it as a method that should hold against quantum computers.",
  corner: "Chips come out a little faster or slower and run hot or cold. A corner is one bad mix of these. Timing has to work at every corner.",
  proof: "A test tries cases one by one. A proof shows that no case can fail, for exactly the thing it describes and nothing more.",
};

function explainWords() {
  for (const b of document.querySelectorAll(".term")) {
    b.type = "button";
    b.setAttribute("aria-expanded", "false");
    let box = null;
    b.onclick = () => {
      if (box) {
        box.remove();
        box = null;
      } else {
        box = Object.assign(document.createElement("p"), { className: "explain", textContent: WORDS[b.dataset.word] });
        box.setAttribute("role", "status");
        b.closest("p, h2, h3, .key, figcaption").after(box);
      }
      b.setAttribute("aria-expanded", String(box !== null));
    };
  }
}

// -------------------------------------------------------------------------------------

function loadModel(start) {
  if (typeof MODEL_WASM === "undefined") {
    $("load-error").hidden = false;
    return;
  }
  const bytes = Uint8Array.from(atob(MODEL_WASM), (c) => c.charCodeAt(0));
  WebAssembly.instantiate(bytes).then(({ instance }) => {
    rm = instance.exports;
    explainWords();
    start();
    $("page").hidden = false;
  });
}
