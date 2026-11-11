// Lettura dei quadri ST e SV del modello 770 (stampa dell'Agenzia delle Entrate).
// Ogni rigo ha due righe di valori sotto due righe di numeri di colonna:
//   «1 2 6 7 8»        mese anno | ritenute | crediti usati | importo versato | interessi
//   «9 10 11 13 14 …»  ravvedimento | note | codice tributo | regione | data di versamento
// Nel modello semplificato (fino al 2016 circa) la seconda riga è «7 8 9 10 11 12 14»:
// l'importo versato e gli interessi stanno lì. Il valore va nella colonna il cui numero
// sta più a destra senza superare la fine del valore (gli importi sono allineati a destra).

export type Riga770 = { pagina: number; celle: string[]; xs: number[]; xe: number[]; testo: string };
export type Rigo = {
  sezione: string | null; mese: number; anno: number; ritenute: string | null; crediti: string | null;
  versato: string | null; interessi: string | null; ravvedimento: boolean; note: string | null;
  tributo: string | null; regione: string | null; data_versamento: string | null; sospeso: string | null; testo: string;
};
export type Quadro770 = {
  identificativo: string; progressivo: string; data_invio: string; quadro: string; anno_modello: number;
  modulo: number | null; righi: Rigo[]; da_controllare: string[];
};

const RE_IMP = /^-?(\d{1,3}(?:\.\d{3})*|\d+),\d{2}$/;
const euro = (t: string | undefined) => (t && RE_IMP.test(t) ? t.replace(/\./g, "").replace(",", ".") : null);

function intestazione(r: Riga770): Array<{ x: number; n: number }> | null {
  const out: Array<{ x: number; n: number }> = [];
  for (let i = 0; i < r.celle.length; i++) {
    for (const p of r.celle[i].split(/\s+/)) {
      if (/^\d{1,2}$/.test(p)) out.push({ x: r.xs[i], n: Number(p) });
      else if (out.length || !/^[A-Za-zàèéìòù]+$/.test(p)) return null; // solo parole a sinistra (Erario, Addizionale…)
    }
  }
  // celle unite («9 10») hanno la stessa x: si separano di poco per tenerle in ordine
  for (let i = 1; i < out.length; i++) if (out[i].x <= out[i - 1].x) out[i].x = out[i - 1].x + 0.5;
  return out.length >= 2 ? out : null;
}

function colonne(h: Array<{ x: number; n: number }>, r: Riga770): Map<number, string[]> {
  const m = new Map<number, string[]>();
  for (let i = 0; i < r.celle.length; i++) {
    // una cella può contenere più valori separati da spazi: si dividono in proporzione
    const parti = r.celle[i].split(/\s+/).filter(Boolean);
    const larg = r.xe[i] - r.xs[i], lung = r.celle[i].length || 1;
    let pos = 0;
    for (const p of parti) {
      const at = r.celle[i].indexOf(p, pos); pos = at + p.length;
      const fine = r.xs[i] + (larg * pos) / lung;
      let col = h[0].n;
      for (const c of h) if (c.x <= fine) col = c.n;
      if (!m.has(col)) m.set(col, []);
      m.get(col)!.push(p);
    }
  }
  return m;
}

export function e770(righe: Riga770[]): boolean {
  const t = righe.slice(0, 15).map((r) => r.testo).join("\n");
  return /Identificativo dichiarazione:/.test(t) && righe.some((r) => /^(?:SEMPLIFICATO )?(?:QUADRO|PROSPETTO) S[TV]$/.test(r.testo.trim()));
}

// Un PDF può essere un quadro solo o la dichiarazione intera (frontespizio, ST, SV, SX…):
// le pagine si dividono per quadro e modulo; si leggono solo ST e SV.
export function leggiTutti770(righe: Riga770[]): { quadri: Quadro770[]; unico: boolean } {
  const testa = righe.filter((r) => r.pagina === righe[0]?.pagina).slice(0, 15);
  const blocchi: Riga770[][] = []; let cur: Riga770[] | null = null, pag = 0, nomi = 0;
  for (const r of righe) {
    if (r.pagina !== pag) {
      pag = r.pagina;
      const pagina = righe.filter((x) => x.pagina === pag);
      const intest = pagina.find((x) => /^(?:SEMPLIFICATO )?(?:QUADRO|PROSPETTO) S[A-Z]$/.test(x.testo.trim()));
      if (intest) { nomi++; cur = /S[TV]$/.test(intest.testo.trim()) ? [] : null; if (cur) blocchi.push(cur); }
    }
    if (cur) cur.push(r);
  }
  const quadri = blocchi.map((b) => leggi770([...testa.map((t) => ({ ...t, pagina: -1 })), ...b])).filter((q): q is Quadro770 => !!q);
  return { quadri, unico: nomi === 1 };
}

export function leggi770(righe: Riga770[]): Quadro770 | null {
  const tutto = righe.map((r) => r.testo).join("\n");
  const id = tutto.match(/Identificativo dichiarazione:\s*(\d+)\s*-\s*(\d+)\s+del\s+(\d{1,2})\/(\d{1,2})\/(\d{4})/);
  const q = tutto.match(/(?:QUADRO|PROSPETTO) (S[TV])\s*(?:\n|$)/);
  if (!id || !q) return null;
  const anno = righe.slice(0, 25).map((r) => r.testo).find((t) => /^(?:SEMPLIFICATO )?(20\d\d)$/.test(t.trim()));
  const annoM = anno ? Number(anno.trim().slice(-4)) : (tutto.match(/\n\s*(?:SEMPLIFICATO\s+)?(20\d\d)\s*\n/)?.[1] ?? null);
  const mod = tutto.match(/Mod\. N\.\s*(\d+)/);
  const out: Quadro770 = {
    identificativo: id[1], progressivo: id[2], data_invio: `${id[5]}-${id[4].padStart(2, "0")}-${id[3].padStart(2, "0")}`,
    quadro: q[1], anno_modello: Number(annoM), modulo: mod ? Number(mod[1]) : null, righi: [], da_controllare: [],
  };
  // h = numeri di colonna in uso; una riga di soli numeri subito dopo un'altra si unisce (stessa intestazione su due y)
  let h: Array<{ x: number; n: number }> | null = null, eraH = false, sez: string | null = null, cur: Rigo | null = null, pag = 0;
  const chiudi = () => { if (cur && !cur.tributo) out.da_controllare.push(`${cur.mese}/${cur.anno}: codice tributo non letto`); };
  for (const r of righe) {
    if (r.pagina !== pag) { pag = r.pagina; h = null; eraH = false; }
    const s = r.testo.match(/Sezione (IV|III|II|I)\b/); if (s) sez = s[1];
    const hh = intestazione(r);
    if (hh) { h = eraH && h ? [...h, ...hh].sort((a, b) => a.x - b.x) : hh; eraH = true; continue; }
    eraH = false;
    if (!h || /^ST\d+$/.test(r.testo.trim())) continue;
    const nums = h.map((c) => c.n);
    const c = colonne(h, r);
    const p = c.get(1);
    if (nums.includes(1)) {
      if (p && p.length >= 2 && /^\d\d$/.test(p[0]) && /^\d{4}$/.test(p[1])) {
        chiudi();
        cur = { sezione: sez, mese: Number(p[0]), anno: Number(p[1]), ritenute: euro(c.get(2)?.[0]), crediti: euro((c.get(6) ?? c.get(5) ?? c.get(4))?.[0]),
          versato: euro(c.get(7)?.[0]), interessi: euro(c.get(8)?.[0]), ravvedimento: false, note: null, tributo: null, regione: null,
          data_versamento: null, sospeso: null, testo: r.testo };
        out.righi.push(cur);
      }
      continue;
    }
    // seconda riga del rigo: può stare su più y (la «X» del ravvedimento a volte è più in alto)
    if (!cur) continue;
    const v = (n: number) => c.get(n);
    if (v(7) && !cur.versato) cur.versato = euro(v(7)![0]);
    if (v(8) && !cur.interessi) cur.interessi = euro(v(8)![0]);
    if ((v(9) ?? []).includes("X")) cur.ravvedimento = true;
    if (v(10)) cur.note = v(10)!.join(" ");
    if (v(11) && !cur.tributo) cur.tributo = v(11)![0];
    if (v(13) && !cur.regione) cur.regione = v(13)![0];
    const d = (v(14) ?? []).join(" ").match(/(\d{2}) (\d{2}) (\d{4})/);
    if (d) cur.data_versamento = `${d[3]}-${d[2]}-${d[1]}`;
    if (v(16)) cur.sospeso = euro(v(16)![0]);
    cur.testo += "\n" + r.testo;
  }
  chiudi();
  return out;
}
