// Shared by every page: loads the Rust model and a few display helpers.
"use strict";

const $ = (id) => document.getElementById(id);
const bit = (word, i) => (word >>> i) & 1;
const binary = (value, width) => value.toString(2).padStart(width, "0");
const signed = (v) => (v > 0 ? "+" + v : v < 0 ? "\u2212" + -v : "0");
const plural = (n, word) => `${n} ${word}${n === 1 ? "" : "s"}`;

let rm; // the Rust functions, set before start() runs

// Picks `count` different positions out of `length`.
function randomPositions(count, length) {
  const left = Array.from({ length }, (_, i) => i);
  return Array.from({ length: count }, () =>
    left.splice(Math.floor(Math.random() * left.length), 1)[0]);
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

function loadModel(start) {
  if (typeof MODEL_WASM === "undefined") {
    $("load-error").hidden = false;
    return;
  }
  const bytes = Uint8Array.from(atob(MODEL_WASM), (c) => c.charCodeAt(0));
  WebAssembly.instantiate(bytes).then(({ instance }) => {
    rm = instance.exports;
    start();
    $("sheet").hidden = false;
  });
}
