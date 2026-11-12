// Lettore dei «Movimenti C/C - On line» (Banco BPM) esportati in CSV: virgola o punto e virgola, punto o virgola decimale.
// Il testo viene riportato nella forma degli estratti ufficiali, così assegni, SDD, F24 e Numia si riconoscono come sempre.
export type Riga = { dc: string; dv: string | null; imp: number; descr: string };

const iso = (g: string): string => { const m = g.trim().match(/^(\d{2})\/(\d{2})\/(\d{4})$/); if (!m) throw new Error(`data non valida: ${g}`); return `${m[3]}-${m[2]}-${m[1]}`; };

export function normalizza(testo: string): string {
  const d = testo.replace(/\s+/g, " ").trim();
  const low = d.toLowerCase();
  let up: string;
  let m = low.match(/^prelievo assegno .*?num:\s*-?\s*(\d+)\s*$/);
  if (m) return "VOSTRO ASSEGNO N. " + m[1];
  if (low.startsWith("vers. contanti")) return "VERSAMENTO CONTANTI";
  if (low.startsWith("int. e comp. - competenze")) return "COMPETENZE";
  m = low.match(/^(addebito diretto sdd|commissioni|bonif\. vs\. favore|rimborso finanz\.|spese|inc\.pos carte credit|incas\. tramite p\.o\.s|pag\. utenze varie) - (.*)$/);
  up = m ? m[2].toUpperCase() : d.toUpperCase();
  up = up.replace(/^VOSTRA DISPOSIZIONE - /, "").replace("ENTRATE - PAG.TO", "ENTRATE PAG.TO").replace("SPESA CON CARTA DI CREDITO NEXI - ", "SPESA CON CARTA DI CREDITO NEXI ");
  const dup = up.match(/^(.*?) - (.*)$/);
  if (dup && !/^(COMM\.SU|COMMISSIONI|IMPOSTA)/.test(up) && !up.includes("DATA INCASSO")) {
    const g1 = dup[1], g2 = dup[2]; const i = g1.indexOf(g2.split(" ")[0]);
    if (i >= 0) up = g1.slice(0, i) + g2;
  }
  return up;
}

// Divide una riga CSV rispettando le virgolette.
function celle(riga: string, sep: string): string[] {
  const out: string[] = []; let cur = ""; let q = false;
  for (let i = 0; i < riga.length; i++) {
    const c = riga[i];
    if (q) { if (c === '"') { if (riga[i + 1] === '"') { cur += '"'; i++; } else q = false; } else cur += c; }
    else if (c === '"') q = true;
    else if (c === sep) { out.push(cur); cur = ""; }
    else cur += c;
  }
  out.push(cur); return out;
}

export function leggiCsv(testo: string): Riga[] {
  const righe = testo.replace(/^﻿/, "").split(/\r?\n/).filter((r) => r.trim() !== "");
  const sep = (righe[0].match(/;/g) || []).length >= (righe[0].match(/,/g) || []).length ? ";" : ",";
  const testa = celle(righe[0], sep).map((x) => x.trim().toLowerCase());
  const col = (nome: string) => { const i = testa.indexOf(nome); if (i < 0) throw new Error(`colonna «${nome}» non trovata`); return i; };
  const iDc = col("data contabile"), iDv = col("data valuta"), iImp = col("importo"), iDiv = col("divisa"), iDes = col("descrizione");
  const out: Riga[] = [];
  for (const r of righe.slice(1)) {
    const c = celle(r, sep);
    if (c[iDiv].trim() !== "EUR") throw new Error(`divisa non gestita: ${c[iDiv]}`);
    const crudo = c[iImp].trim();
    // con il punto e virgola la virgola è il decimale; con la virgola come separatore il decimale è il punto
    const imp = Number(sep === ";" ? crudo.replace(/\./g, "").replace(",", ".") : crudo.replace(/,/g, ""));
    if (!Number.isFinite(imp)) throw new Error(`importo non valido: ${crudo}`);
    out.push({ dc: iso(c[iDc]), dv: c[iDv].trim() ? iso(c[iDv]) : null, imp: Math.round(imp * 100) / 100, descr: normalizza(c[iDes]) });
  }
  // il file va dal più recente al più vecchio: si carica in ordine cronologico
  return out.reverse();
}
