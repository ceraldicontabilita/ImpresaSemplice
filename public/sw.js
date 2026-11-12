// Service worker minimo dell'app dell'albergatore: nessuna cache dei dati (credito e QR vengono sempre dal server).
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));
self.addEventListener("fetch", () => { /* rete diretta */ });
