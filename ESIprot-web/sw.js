"use strict";
// Change the version whenever any file changes, so phones pick up the update.
const CACHE = "esiprot-v6";
const FILES = ["./", "calc.js", "app.js", "style.css", "manifest.webmanifest", "icon-180.png", "icon-192.png", "icon-512.png", "LICENSE.txt"];

self.addEventListener("install", e => e.waitUntil(
  caches.open(CACHE).then(c => c.addAll(FILES.map(f => new Request(f, { cache: "reload" })))).then(() => self.skipWaiting())
));
self.addEventListener("activate", e => e.waitUntil(
  // Other apps can share this web address, so only remove this app's old caches.
  caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith("esiprot-") && k !== CACHE).map(k => caches.delete(k))))
    .then(() => self.clients.claim())
));
self.addEventListener("fetch", e => {
  if (e.request.method !== "GET" || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith(caches.open(CACHE).then(async c => {
    const hit = await c.match(e.request, { ignoreSearch: true });
    if (hit) return hit;
    try { return await fetch(e.request); }
    catch (err) { if (e.request.mode === "navigate") return c.match("./"); throw err; }
  }));
});
