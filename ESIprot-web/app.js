"use strict";
const $ = id => document.getElementById(id);
const EXAMPLE = ["1091.7", "1182.5", "1290.0", "1418.8", "1576.3", "1773.3", "", "", ""];
const KEY = "esiprot-inputs";

for (let i = 1; i <= 9; i++) {
  const row = document.createElement("label");
  row.className = "row";
  row.innerHTML = `<span>Peak ${i}</span><input class="mz" inputmode="decimal" autocomplete="off" placeholder="m/z">`;
  $("peaks").append(row);
}
const peakInputs = [...document.querySelectorAll(".mz")];
const allInputs = [...peakInputs, $("min"), $("max")];

function save() { try { localStorage.setItem(KEY, JSON.stringify(allInputs.map(e => e.value))); } catch {} }
function restore() {
  try {
    const saved = JSON.parse(localStorage.getItem(KEY));
    if (Array.isArray(saved) && saved.length === allInputs.length) allInputs.forEach((e, i) => { e.value = String(saved[i]); });
  } catch {}
}
const fmt = v => v.toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 });

function showEmpty() { $("output").hidden = true; $("problem").hidden = true; $("empty").hidden = false; }
function setPeaks(values) { peakInputs.forEach((e, i) => { e.value = values[i] || ""; }); save(); showEmpty(); }

function render(r) {
  $("mass").textContent = `${fmt(r.mass)} Da`;
  $("deviation").textContent = `${fmt(r.deviation)} Da`;
  $("byPeak").replaceChildren(...r.peaks.map(p => {
    const li = document.createElement("li");
    li.className = "peak";
    for (const [cls, text] of [["", `m/z ${fmt(p.mz)}`], ["charge", `${p.charge}+`], ["sub", `${fmt(p.mass)} Da`], ["sub end", `error ${fmt(p.error)} Da`]]) {
      const s = document.createElement("span"); s.className = cls; s.textContent = text; li.append(s);
    }
    return li;
  }));
}

$("form").addEventListener("submit", e => {
  e.preventDefault();
  document.activeElement?.blur();
  showEmpty();
  $("empty").hidden = true;
  try {
    render(ESIprot.calculate(ESIprot.peaks(peakInputs.map(x => x.value)), ESIprot.number($("min").value), ESIprot.number($("max").value)));
    $("output").hidden = false;
  } catch (err) {
    $("problem").textContent = err.message;
    $("problem").hidden = false;
  }
  // In one column the results sit below the form, so bring them into view.
  // Not smoothly: iOS web apps then leave the fixed buttons at the wrong height.
  if (!matchMedia("(min-width: 640px)").matches) $("results").scrollIntoView({ block: "start" });
});
allInputs.forEach(e => e.addEventListener("input", () => { save(); showEmpty(); }));
$("example").addEventListener("click", () => setPeaks(EXAMPLE));
$("clear").addEventListener("click", () => setPeaks([]));
restore();

const root = document.documentElement;
const installed = matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
function adapt() {
  // The keyboard shrinks the visible area but not the page. Multiplying by scale ignores pinch zoom.
  const v = window.visualViewport;
  root.classList.toggle("typing", !!v && allInputs.includes(document.activeElement) && v.height * v.scale < root.clientHeight - 150);
  // A wide inset on the right only is iPhone Duo's side strip. Other iPhones on their side have one at each end.
  // In a browser tab, Safari's own buttons fill it.
  const inset = getComputedStyle(document.body);
  root.classList.toggle("side", installed && parseFloat(inset.paddingRight) >= 60 && parseFloat(inset.paddingLeft) < 20);
}
window.visualViewport?.addEventListener("resize", adapt);
addEventListener("resize", adapt);
document.addEventListener("focusin", adapt);
document.addEventListener("focusout", () => setTimeout(adapt));
adapt();

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js")
    .then(() => navigator.serviceWorker.ready)
    .then(() => { $("offline").textContent = "✓ Saved on this device. Works offline."; })
    .catch(() => { $("offline").textContent = "Couldn't save for offline use. Reload while online to try again."; });
} else {
  $("offline").textContent = "This browser can't save the app for offline use.";
}
