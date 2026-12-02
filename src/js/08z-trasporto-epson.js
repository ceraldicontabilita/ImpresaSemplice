  // ── Stampa diretta sulla Epson TM-T20III di rete (ePOS-Print XML), come nel vecchio gestionale ──
  const EPOS_LARGHEZZA = 576, EPOS_NS = "http://www.epson-pos.com/schemas/2011/03/epos-print";
  const MSG_EPOS = { DeviceNotFound: "risponde ma non trova il dispositivo con questo ID: controlla l'ID dispositivo ePOS nella configurazione web", SchemaError: "non ha accettato il comando", PrintSystemError: "segnala un errore del sistema di stampa: spegnila e riaccendila", EPTR_COVER_OPEN: "ha il coperchio aperto", EPTR_REC_EMPTY: "ha finito la carta", EPTR_CUTTER: "ha la taglierina bloccata", EPTR_MECHANICAL: "ha un errore meccanico", EX_DEVICE_BUSY: "è occupata con un altro lavoro: riprova tra qualche secondo", EX_TIMEOUT: "non ha finito di stampare in tempo: controlla carta e coperchio" };
  function righeCanvas(ctx, testo, maxW) { const out = []; let cur = ""; String(testo || "").split(/\s+/).filter(Boolean).forEach((w) => { const t = cur ? cur + " " + w : w; if (cur && ctx.measureText(t).width > maxW) { out.push(cur); cur = w; } else cur = t; }); if (cur) out.push(cur); return out; }
  function rasterizza(data, w, h, soglia) { const per = Math.ceil(w / 8), out = new Uint8Array(per * h); for (let y = 0; y < h; y++) for (let xx = 0; xx < w; xx++) { const i = (y * w + xx) * 4; const lum = data[i + 3] === 0 ? 255 : 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]; if (lum < (soglia || 160)) out[y * per + (xx >> 3)] |= 0x80 >> (xx & 7); } return out; }
  function eposImmagine(bytes, w, h) { let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return '<image width="' + w + '" height="' + h + '" color="color_1" mode="mono">' + btoa(b) + '</image>';
  }
  function eposDocumentoImmagini(immagini) {
    return '<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><epos-print xmlns="' + EPOS_NS + '">' + immagini.join('') + '<feed line="2"/><cut type="feed"/></epos-print></s:Body></s:Envelope>'; }
  function xmlEpos(bytes, w, h) { return eposDocumentoImmagini([eposImmagine(bytes, w, h)]); }
  async function inviaEpos(ip, devid, xml) {
    if (!ip) throw new Error("Scrivi l'indirizzo IP della stampante.");
    if (!/^[A-Za-z0-9_.-]{1,30}$/.test(devid)) throw new Error("ID dispositivo ePOS non valido: solo lettere, cifre, «_», «.» e «-», al massimo 30 caratteri.");
    const ctrl = new AbortController(); const t = setTimeout(() => ctrl.abort(), 12000); let res;
    try { res = await fetch("https://" + ip + "/cgi-bin/epos/service.cgi?devid=" + encodeURIComponent(devid) + "&timeout=10000", { method: "POST", headers: { "Content-Type": "text/xml; charset=utf-8", SOAPAction: '""' }, body: xml, signal: ctrl.signal, targetAddressSpace: "local" }); }
    catch (e) { throw new Error(e.name === "AbortError" ? "La stampante non risponde (" + ip + "): controlla che sia accesa, nella stessa rete wifi e che l'IP sia giusto." : "Non riesco a parlare con la stampante. Controlla: 1) apri https://" + ip + " in Chrome e accetta il certificato; 2) consenti a Chrome l'accesso alla rete locale (lucchetto accanto all'indirizzo); 3) stampante accesa e IP giusto; 4) ePOS-Print attivo nella configurazione web."); }
    finally { clearTimeout(t); }
    if (!res.ok) throw new Error("La stampante ha risposto con errore " + res.status + ": verifica che ePOS-Print sia attivo nella sua configurazione web.");
    const corpo = await res.text(); if (/success="true"/i.test(corpo)) return true;
    const code = (corpo.match(/code="([^"]*)"/i) || [])[1] || ""; throw new Error("La stampante " + (MSG_EPOS[code] || "ha rifiutato il lavoro" + (code ? " (" + code + ")" : "")) + ".");
  }
