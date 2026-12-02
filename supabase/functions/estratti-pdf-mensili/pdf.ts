// Costruisce i PDF mensili «fatti dal gestionale» per Nexi (carta di credito) e SumUp, dai dati di nexi_estratto_documento / sumup_estratto_documento.
// Funzioni pure: nessun accesso a rete o database. La parte comune (Foglio: pagine, tabelle con intestazione ripetuta) è la stessa di paypal-estratto-pdf/pdf.ts.
import { PDFDocument, PDFFont, PDFPage, StandardFonts, rgb } from "npm:pdf-lib@1.17.1";

export type Rec = Record<string, any>;
export const NOMI = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];
export const W = 841.89, H = 595.28, M = 28;
export const BLU = rgb(0.122, 0.306, 0.471), GRIGIO = rgb(0.6, 0.6, 0.6), CHIARO = rgb(0.867, 0.91, 0.953), VERDE = rgb(0.886, 0.937, 0.855), GIALLO = rgb(1, 0.949, 0.8);

export const n2 = (v: unknown) => {
  const x = Number(v); if (!isFinite(x)) return "";
  const [i, d] = Math.abs(x).toFixed(2).split(".");
  return (x < 0 && Math.abs(x) >= 0.005 ? "-" : "") + i.replace(/\B(?=(\d{3})+(?!\d))/g, ".") + "," + d;
};
export const dd = (iso: unknown) => (iso ? String(iso).slice(8, 10) + "/" + String(iso).slice(5, 7) + "/" + String(iso).slice(0, 4) : "");

export class Foglio {
  doc: PDFDocument; f!: PDFFont; b!: PDFFont; page!: PDFPage; y = 0; ch: Set<number>[] = [];
  pagine: PDFPage[] = [];
  constructor(doc: PDFDocument) { this.doc = doc; }
  async init() {
    this.f = await this.doc.embedFont(StandardFonts.Helvetica); this.b = await this.doc.embedFont(StandardFonts.HelveticaBold);
    this.ch = [new Set(this.f.getCharacterSet()), new Set(this.b.getCharacterSet())];
    this.nuova();
  }
  nuova() { this.page = this.doc.addPage([W, H]); this.pagine.push(this.page); this.y = H - M; }
  pulisci(s: unknown, bold = false): string {
    const set = this.ch[bold ? 1 : 0];
    let out = "";
    for (const c of String(s ?? "").replace(/\r/g, "").replace(/[\u00A0\u2007\u202F]/g, " ").replace(/\t/g, " ")) {
      const cp = c.codePointAt(0)!;
      if (c === "\n") out += c;
      else if (set.has(cp)) out += c;
      else if (c === "\u2192") out += "->";
      else if (/[\u2010-\u2015\u2212]/.test(c)) out += "-";
      else if (/[\u2018\u2019]/.test(c)) out += "'";
      else if (/[\u201C\u201D]/.test(c)) out += '"';
      else out += "?";
    }
    return out;
  }
  righe(testo: unknown, w: number, size: number, bold = false): string[] {
    const font = bold ? this.b : this.f, out: string[] = [];
    for (const par of this.pulisci(testo, bold).split("\n")) {
      let riga = "";
      for (let parola of par.split(/ +/)) {
        while (font.widthOfTextAtSize(parola, size) > w) {
          let k = parola.length; while (k > 1 && font.widthOfTextAtSize(parola.slice(0, k), size) > w) k--;
          if (riga) { out.push(riga); riga = ""; }
          out.push(parola.slice(0, k)); parola = parola.slice(k);
        }
        const prova = riga ? riga + " " + parola : parola;
        if (riga && font.widthOfTextAtSize(prova, size) > w) { out.push(riga); riga = parola; } else riga = prova;
      }
      out.push(riga);
    }
    return out;
  }
  spazio(h: number) { if (this.y - h < M + 14) this.nuova(); }
  testo(t: unknown, size = 9, bold = false, colore = rgb(0.07, 0.07, 0.07), w = W - 2 * M) {
    const lh = size * 1.25;
    for (const r of this.righe(t, w, size, bold)) {
      this.spazio(lh); this.page.drawText(r, { x: M, y: this.y - size, size, font: bold ? this.b : this.f, color: colore }); this.y -= lh;
    }
  }
  titolo(t: string) { this.y -= 8; this.spazio(30); this.testo(t, 11.5, true, BLU); this.y -= 2; }
  // tabella con intestazione ripetuta a ogni pagina; col = { t, w, n? (allineata a destra) }
  tabella(col: Array<{ t: string; w: number; n?: boolean }>, rig: string[][], opz: { size?: number; testa?: ReturnType<typeof rgb>; testaTesto?: ReturnType<typeof rgb>; fondo?: ReturnType<typeof rgb>; senzaTesta?: boolean; boldCol0?: boolean; compatta?: boolean } = {}) {
    const size = opz.size ?? 7.2, lh = size * 1.22, pad = 2.6;
    const tot = col.reduce((s, c) => s + c.w, 0), sc = opz.compatta ? 1 : (W - 2 * M) / tot, cw = col.map((c) => c.w * sc);
    const disegnaTesta = () => {
      if (opz.senzaTesta) return;
      const ls = col.map((c, i) => this.righe(c.t, cw[i] - 2 * pad, size, true)), h = Math.max(...ls.map((l) => l.length)) * lh + 2 * pad;
      this.spazio(h + 20); let x = M;
      col.forEach((c, i) => {
        this.page.drawRectangle({ x, y: this.y - h, width: cw[i], height: h, color: opz.testa ?? BLU, borderColor: GRIGIO, borderWidth: 0.4 });
        ls[i].forEach((r, k) => this.page.drawText(r, { x: x + pad, y: this.y - pad - size - k * lh + 1, size, font: this.b, color: opz.testaTesto ?? rgb(1, 1, 1) }));
        x += cw[i];
      });
      this.y -= h;
    };
    disegnaTesta();
    for (const r of rig) {
      const ls = r.map((c, i) => this.righe(c, cw[i] - 2 * pad, size, !!(opz.boldCol0 && i === 0)).slice(0, 60)), h = Math.max(...ls.map((l) => l.length), 1) * lh + 2 * pad;
      if (this.y - h < M + 14) { this.nuova(); disegnaTesta(); }
      let x = M;
      ls.forEach((cel, i) => {
        this.page.drawRectangle({ x, y: this.y - h, width: cw[i], height: h, color: opz.fondo, borderColor: GRIGIO, borderWidth: 0.4 });
        const bold = !!(opz.boldCol0 && i === 0), font = bold ? this.b : this.f;
        cel.forEach((rr, k) => {
          const px = col[i].n ? x + cw[i] - pad - font.widthOfTextAtSize(rr, size) : x + pad;
          this.page.drawText(rr, { x: px, y: this.y - pad - size - k * lh + 1, size, font, color: rgb(0.07, 0.07, 0.07) });
        });
        x += cw[i];
      });
      this.y -= h;
    }
    this.y -= 4;
  }
}


const NERO = rgb(0.07, 0.07, 0.07);
async function nuovoPdf(titolo: string, generatoIl: string) {
  const pdf = await PDFDocument.create();
  pdf.setTitle(titolo); pdf.setAuthor("ImpresaSemplice"); pdf.setCreationDate(new Date(generatoIl));
  const fg = new Foglio(pdf); await fg.init();
  return { pdf, fg };
}
function pie(fg: Foglio, titolo: string) {
  const n = fg.pagine.length;
  fg.pagine.forEach((p, i) => p.drawText(fg.pulisci(titolo + " - Ceraldi Group S.r.l. - pagina " + (i + 1) + " di " + n), { x: M, y: M - 12, size: 7, font: fg.f, color: rgb(0.4, 0.4, 0.4) }));
}
const AVVISO = "Non è il PDF ufficiale: è il documento fatto dai dati contabili del gestionale. Il riferimento al PDF ufficiale, dove disponibile, è indicato qui sotto.";

// ───────────────────────── Nexi: estratto della carta di credito
export async function pdfNexi(docu: Rec, anno: number, mese: number, generatoIl: string): Promise<Uint8Array> {
  const estratti: Rec[] = docu?.estratti ?? [];
  const titolo = "Estratto carta di credito Nexi - " + NOMI[mese - 1] + " " + anno;
  const { pdf, fg } = await nuovoPdf(titolo + " con i documenti", generatoIl);
  fg.testo(titolo + " con i documenti", 17, true, BLU);
  fg.testo("Generato il " + dd(generatoIl.slice(0, 10)) + " dal gestionale ImpresaSemplice, dai dati contabili. " + AVVISO, 8);
  const senzaTutti: string[][] = [];
  for (const e of estratti) {
    const righe: Rec[] = e.righe ?? [];
    const somma = righe.reduce((s, r) => s + Number(r.importo), 0);
    const quadra = righe.length === Number(e.movimenti) && Math.abs(somma - Number(e.spese)) < 0.005;
    const b = e.banca;
    fg.titolo("Carta con finale " + e.carta + " - estratto con chiusura al " + dd(e.chiusura));
    fg.tabella([{ t: "", w: 150 }, { t: "", w: 636 }], [
      ["Estratto ufficiale Nexi", (e.nome_file ?? "") + (e.drive_id ? " (su Drive: https://drive.google.com/file/d/" + e.drive_id + "/view)" : "")],
      ["Addebito sul conto Banco BPM", b ? "BPM " + dd(b.data) + ": " + n2(Math.abs(Number(b.importo))) + " (mov. " + b.mov + ")" + (b.mandato ? " - mandato SEPA (SDD) " + b.mandato + " - Nexi Payments S.p.A." : "") : "Addebito di " + n2(e.addebito) + " non trovato tra i movimenti della banca: da controllare"],
      ["Controllo", quadra ? "Coerente: " + righe.length + " movimenti come nell'estratto ufficiale e somma " + n2(somma) + " = spese dell'estratto." : "ATTENZIONE: non coincide con l'estratto ufficiale (movimenti " + righe.length + " contro " + e.movimenti + ", somma " + n2(somma) + " contro spese " + n2(e.spese) + "): da controllare."],
    ], { senzaTesta: true, boldCol0: true, size: 8 });
    fg.tabella([{ t: "Riepilogo dell'estratto", w: 230 }, { t: "EUR", w: 90, n: true }], [
      ["Saldo precedente", n2(e.precedente)], ["Spese del periodo", n2(e.spese)], ["Imposta di bollo", n2(e.bollo)], ["Spese di invio", n2(e.spese_invio)], ["Addebito totale", n2(e.addebito)],
    ], { size: 8, compatta: true });
    const rig: string[][] = righe.map((r) => {
      const c: Rec[] = r.candidati ?? [];
      const nota = c.length ? "Possibile documento con lo stesso importo (da verificare): " + c.map((x) => x.fonte + " " + (x.riferimento ?? "") + (x.data ? " del " + dd(x.data) : "")).join(" / ") : "Nessun documento con lo stesso importo trovato";
      if (!c.length) senzaTutti.push([dd(r.data), String(r.descrizione ?? ""), n2(r.importo), "carta " + e.carta + ", chiusura " + dd(e.chiusura)]);
      return [dd(r.data), String(r.descrizione ?? ""), n2(r.importo), nota];
    });
    fg.tabella([{ t: "Data", w: 70 }, { t: "Esercente", w: 230 }, { t: "Importo EUR", w: 80, n: true }, { t: "Documento collegato / nota", w: 406 }], rig);
  }
  fg.titolo("Pagamenti con la carta senza un documento con lo stesso importo: " + senzaTutti.length);
  if (senzaTutti.length) fg.tabella([{ t: "Data", w: 70 }, { t: "Esercente", w: 260 }, { t: "Importo EUR", w: 80, n: true }, { t: "Estratto", w: 376 }], senzaTutti, { testa: GIALLO, testaTesto: NERO });
  else fg.testo("Tutti i pagamenti hanno un documento con lo stesso importo (da verificare).");
  fg.testo("«Documento con lo stesso importo» non prova il collegamento: è un candidato trovato per importo e data vicina. I pagamenti in valuta estera possono non trovarlo perché la carta addebita in euro.", 7.5, false, rgb(0.3, 0.3, 0.3));
  pie(fg, titolo);
  return await pdf.save();
}

// ───────────────────────── SumUp: resoconto del mese
export async function pdfSumup(docu: Rec, anno: number, mese: number, generatoIl: string): Promise<Uint8Array> {
  const giorni: Rec[] = docu?.giorni ?? [], m: Rec | null = docu?.mese ?? null, co: Rec | null = docu?.coerenza ?? null, c: Rec | null = docu?.conto ?? null, giro: Rec[] = docu?.giroconti ?? [], usc: Rec[] = docu?.uscite ?? [];
  const titolo = "Resoconto conto SumUp - " + NOMI[mese - 1] + " " + anno;
  const { pdf, fg } = await nuovoPdf(titolo + " con giroconti e pagamenti", generatoIl);
  const somma = (k: string) => giorni.reduce((s, g) => s + Number(g[k] ?? 0), 0);
  const tot = { lordo: somma("lordo"), att: somma("in_attesa"), comm: somma("commissioni"), rimb: somma("rimborsi"), dep: somma("depositato") };
  const ultimo = new Date(Date.UTC(anno, mese, 0)).getUTCDate(), mm = String(mese).padStart(2, "0");
  fg.testo(titolo + " con giroconti e pagamenti", 17, true, BLU);
  fg.testo("Generato il " + dd(generatoIl.slice(0, 10)) + " dal gestionale ImpresaSemplice, dai resoconti SumUp. " + AVVISO, 8);
  fg.y -= 5;
  fg.tabella([{ t: "", w: 150 }, { t: "", w: 636 }], [
    ["Periodo", "dal 01/" + mm + "/" + anno + " al " + ultimo + "/" + mm + "/" + anno],
    ["Resoconti giornalieri letti", giorni.length + " giorni (somma dei resoconti giornalieri SumUp)"],
    ["Resoconto mensile ufficiale", m ? (m.nome_file ?? "") + (m.drive_id ? " (su Drive: https://drive.google.com/file/d/" + m.drive_id + "/view)" : "") + "\n" + (co ? (co.coerente ? "Coerente: i resoconti giornalieri danno gli stessi totali del resoconto mensile." : "ATTENZIONE: i resoconti giornalieri non danno gli stessi totali del resoconto mensile: da controllare.") : "") : "non ancora caricato: i totali sono la somma dei resoconti giornalieri"],
  ], { senzaTesta: true, boldCol0: true, size: 8 });
  fg.titolo("Riepilogo del mese");
  fg.tabella([{ t: "Voce", w: 260 }, { t: "EUR", w: 100, n: true }], [
    ["Incassato lordo", n2(tot.lordo)], ["Di cui ancora in attesa di versamento", n2(tot.att)], ["Commissioni SumUp", n2(tot.comm)], ["Rimborsi e detrazioni", n2(tot.rimb)], ["Depositato da SumUp (versato)", n2(tot.dep)],
  ], { size: 8, compatta: true });
  fg.titolo("Conto SumUp: movimenti del mese");
  if (c && c.righe > 0) {
    const ent = Number(c.entrate), gir = Number(c.uscite_giroconti), alt = Number(c.uscite_altre), ini = Number(c.saldo_inizio), fin = Number(c.saldo_fine);
    fg.tabella([{ t: "Voce", w: 300 }, { t: "EUR", w: 100, n: true }], [
      ["Saldo del conto SumUp a inizio mese", n2(ini)], ["Versamenti SumUp ricevuti sul conto", n2(ent)], ["Giroconti verso il conto Banco BPM", n2(gir)],
      ["Bonifici a dipendenti, fornitori e altri", n2(alt)], ["Saldo del conto SumUp a fine mese", n2(fin)],
    ], { size: 8, compatta: true });
    const api = Number(c.api_versamenti), dif = ent - api;
    fg.testo("Registro del conto SumUp caricato dal titolare per il periodo dal " + dd(c.registro_dal) + " al " + dd(c.registro_al) + ". Controllo: saldo iniziale + entrate + uscite = " + n2(ini + ent + gir + alt) + (Math.abs(ini + ent + gir + alt - fin) < 0.005 ? " = saldo finale." : ": NON coincide con il saldo finale, da controllare.") + " Versamenti letti dalle API SumUp nel mese: " + n2(api) + (Math.abs(dif) < 0.005 ? " (uguali alle entrate del registro)." : " (differenza con le entrate del registro: " + n2(dif) + ")."), 8);
    fg.titolo("Giroconti dal conto SumUp al conto Banco BPM");
    if (giro.length) fg.tabella([{ t: "Data", w: 70 }, { t: "Importo EUR", w: 90, n: true }, { t: "Accredito in banca BPM", w: 626 }], giro.map((g) => [dd(g.data), n2(g.importo), g.banca ? "BPM " + dd(g.banca.data) + " (mov. " + g.banca.mov + ")" : "accredito non trovato in banca: da controllare"]), { testa: VERDE, testaTesto: NERO });
    else fg.testo("Nessun giroconto nel mese.");
    fg.titolo("Bonifici dal conto SumUp a dipendenti, fornitori e altri: " + usc.length);
    if (usc.length) fg.tabella([{ t: "Data", w: 70 }, { t: "A chi (nome e IBAN dalla ricevuta)", w: 330 }, { t: "Importo EUR", w: 90, n: true }, { t: "Causale", w: 296 }], usc.map((u) => [dd(u.data), String(u.a_chi ?? ""), n2(u.importo), u.causale ? String(u.causale) : "non registrata qui: vedi la ricevuta del bonifico"]));
    else fg.testo("Nessun bonifico nel mese.");
  } else fg.testo("Registro del conto SumUp non caricato per questo mese (registro dal " + dd(c?.registro_dal) + " al " + dd(c?.registro_al) + "): non si possono mostrare saldi e pagamenti.");
  fg.titolo("Resoconti giornalieri");
  fg.tabella([{ t: "Giorno", w: 70 }, { t: "Lordo", w: 90, n: true }, { t: "In attesa", w: 90, n: true }, { t: "Commissioni", w: 90, n: true }, { t: "Rimborsi / detrazioni", w: 100, n: true }, { t: "Depositato", w: 90, n: true }, { t: "PDF ufficiale del giorno", w: 256 }],
    giorni.map((g) => [dd(g.data), n2(g.lordo), n2(g.in_attesa), n2(g.commissioni), n2(g.rimborsi), n2(g.depositato), g.drive_id ? "https://drive.google.com/file/d/" + g.drive_id + "/view" : ""]));
  pie(fg, titolo);
  return await pdf.save();
}
