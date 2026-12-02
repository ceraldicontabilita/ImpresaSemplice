  const URL_DB = "https://qswbzkfyphpzivjogthe.supabase.co";
  const CHIAVE_PUBBLICA = "sb_publishable_8HozqKCYGdsUh2ai1Euk8g_QvlqG2ir"; // chiave pubblica: da sola non legge nulla
  const $ = (id) => document.getElementById(id);
  const avviso = (testo, ok) => { const a = $("avviso"); a.textContent = testo || ""; a.hidden = !testo; a.className = "msg" + (ok ? " ok" : ""); };
  const euro = (v) => v === null || v === undefined ? "non indicato"
    : !Number.isFinite(Number(v)) || String(v).trim()==="" ? "Da verificare"
    : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €";
  // Un elemento con attributi e, dopo, testo o altri elementi (stringhe e numeri diventano testo; null, undefined e false si saltano).
  const el = (tag, attrs = {}, ...figli) => { const e = document.createElement(tag); Object.entries(attrs).forEach(([k, v]) => e.setAttribute(k, v)); figli.flat(Infinity).forEach((f) => { if (f === undefined || f === null || f === false) return; e.append(f instanceof Node ? f : document.createTextNode(String(f))); }); return e; };

