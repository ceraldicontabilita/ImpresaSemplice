// Costruisce il PDF «Estratto conto PayPal con le fatture pagate» di un mese, dai dati di paypal_estratto_documento(anno, mese).
// Stesso contenuto del documento che il gestionale apre con «Genera estratto conto PayPal» (public/index.html, generaEstrattoPaypal):
// riferimenti del conto, riepilogo, cronologia, fatture pagate, verbali PagoPA, pagamenti senza fattura.
// Funzione pura: nessun accesso a rete o database (così si prova anche fuori da Supabase).
import { PDFDocument, PDFFont, PDFPage, StandardFonts, rgb } from "npm:pdf-lib@1.17.1";

type Rec = Record<string, any>;
const NOMI = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];
const TRASF = /^(non riconosciuto|codice T0403|Trasferimento)/i;
const W = 841.89, H = 595.28, M = 28;
const BLU = rgb(0.122, 0.306, 0.471), GRIGIO = rgb(0.6, 0.6, 0.6), CHIARO = rgb(0.867, 0.91, 0.953), VERDE = rgb(0.886, 0.937, 0.855), GIALLO = rgb(1, 0.949, 0.8);

const n2 = (v: unknown) => {
  const x = Number(v); if (!isFinite(x)) return "";
  const [i, d] = Math.abs(x).toFixed(2).split(".");
  return (x < 0 && Math.abs(x) >= 0.005 ? "-" : "") + i.replace(/\B(?=(\d{3})+(?!\d))/g, ".") + "," + d;
};
const dd = (iso: unknown) => (iso ? String(iso).slice(8, 10) + "/" + String(iso).slice(5, 7) + "/" + String(iso).slice(0, 4) : "");
const maius = (s: string) => (s ? s.charAt(0).toUpperCase() + s.slice(1) : s);
const tipoEt = (t: string) => /^Bonifico bancario sul conto/i.test(t) ? "Caricamento dal conto BPM (Bonifico bancario sul conto PayPal)" : /^Conversione di valuta/i.test(t) ? "Conversione di valuta" : TRASF.test(t) ? "Trasferimento avviato dall'utente" : /^Versamento generico con carta/i.test(t) ? "Versamento generico con carta" : t;

class Foglio {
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

export async function costruisciPdf(docu: Rec, anno: number, mese: number, generatoIl: string): Promise<Uint8Array> {
  const righe: Rec[] = docu?.righe ?? [], conto: Rec = docu?.conto ?? {}, uff: Rec | null = docu?.ufficiale ?? null;
  const pdf = await PDFDocument.create();
  const titolo = "Estratto conto PayPal - " + NOMI[mese - 1] + " " + anno;
  pdf.setTitle(titolo + " con le fatture pagate"); pdf.setAuthor("ImpresaSemplice"); pdf.setCreationDate(new Date(generatoIl));
  const fg = new Foglio(pdf); await fg.init();

  // ── elaborazione delle righe (stessa logica del documento nel gestionale)
  const paid: string[][] = [], senza: string[][] = [], pagopaL: string[][] = [], tot: Record<string, Rec> = {};
  const corpo = righe.map((x) => {
    const ff: Rec[] = x.fatture ?? [], imp = Number(x.importo), tar = Number(x.tariffa ?? 0);
    const t = tot[x.valuta] ?? (tot[x.valuta] = { inv: 0, ric: 0, trasfAdd: 0, dep: 0, tar: 0, trasf: 0 });
    if (/^Pagamento/i.test(x.tipo)) { if (imp < 0) t.inv += imp; else t.ric += imp; }
    else if (TRASF.test(x.tipo)) t.trasfAdd += imp;
    else if (/^(Bonifico bancario sul conto|Versamento generico con carta|Rimborso|Accredito)/i.test(x.tipo)) t.dep += imp;
    else if (/^Conversione/i.test(x.tipo)) t.trasf += imp;
    t.tar += tar;
    const fattTxt = (f: Rec) => f.fornitore + " n. " + f.numero + " del " + dd(f.data) + ", totale " + n2(f.totale) + " " + f.valuta + (f.estera ? " - fattura estera (" + f.iva + "), inversione contabile" : "");
    let fcol = ff.map(fattTxt).join("\n");
    const pp: Rec[] = x.pagopa ?? [];
    if (ff.length) ff.forEach((f) => paid.push([f.fornitore, String(f.numero), dd(f.data), n2(f.totale) + " " + f.valuta, String(x.ora).slice(0, 10), n2(imp) + " " + x.valuta]));
    else if (pp.length) {
      fcol = "Pagamento di verbale PagoPA (non è una fattura): " + pp.map((g) => (g.verbale ? "verbale " + g.verbale : g.oggetto || "ricevuta senza numero") + (g.targa ? ", targa " + g.targa : "") + (g.ente ? ", " + g.ente : "") + (g.conducente ? ", conducente " + g.conducente : "") + " (" + n2(g.importo) + " + " + n2(g.commissione) + " di commissione = " + n2(g.totale) + ")").join(" / ") + (pp.length > 1 ? "\nDue ricevute con stesso importo e data: da abbinare." : "") + "\nRicevuta PagoPA già registrata.";
      pagopaL.push([String(x.ora).slice(0, 10), x.descrizione ?? "", n2(imp) + " " + x.valuta, pp.map((g) => (g.verbale || g.oggetto || "senza numero") + (g.targa ? " " + g.targa : "") + (g.conducente ? " (" + g.conducente + ")" : "")).join(" / ")]);
    } else if (x.senza_fattura) {
      fcol = /fattura/i.test(x.senza_fattura) ? maius(x.senza_fattura) : "Nessuna fattura: " + x.senza_fattura;
      senza.push([String(x.ora).slice(0, 10), x.descrizione ?? "", n2(imp) + " " + x.valuta, x.senza_fattura]);
    }
    if (x.nota) fcol += (fcol ? "\n" : "") + x.nota;
    const sdd = String(x.banca_descr ?? "").match(/SDD CORE: (\S+)/);
    const banca = x.banca_mov ? "BPM " + dd(x.banca_data) + ": " + n2(Math.abs(Number(x.banca_importo))) + " (mov. " + x.banca_mov + ")" + (sdd ? "\nMandato SDD " + sdd[1] : "") : "";
    return [String(x.ora ?? ""), tipoEt(String(x.tipo ?? "")), (x.descrizione === tipoEt(String(x.tipo ?? "")) ? "" : String(x.descrizione ?? "")) + (x.email ? "\n" + x.email : ""),
      String(x.valuta ?? ""), n2(imp), n2(tar), n2(imp - tar), String(x.transaction_id ?? ""), banca, fcol];
  });
  const valute = Object.keys(tot);
  const eur = tot.EUR ? tot.EUR.inv + tot.EUR.ric + tot.EUR.trasfAdd + tot.EUR.dep + tot.EUR.trasf - tot.EUR.tar : 0;
  const quadra = !!uff && righe.length === Number(uff.movimenti) && Math.abs(eur - (Number(uff.saldo_finale) - Number(uff.saldo_iniziale))) < 0.005;

  // ── pagina 1: intestazione e riferimenti
  fg.testo(titolo + " con le fatture pagate", 17, true, BLU);
  fg.testo("Generato il " + dd(generatoIl.slice(0, 10)) + " dal gestionale ImpresaSemplice, dai dati contabili.", 8.5);
  fg.y -= 5;
  const ultimo = new Date(Date.UTC(anno, mese, 0)).getUTCDate(), mm = String(mese).padStart(2, "0");
  const rif: string[][] = [
    ["Codice conto commerciante", String(conto.codice_conto_commerciante ?? "")], ["ID PayPal", String(conto.id_paypal ?? "")],
    ["Intestatario", (conto.intestatario ?? "") + ", " + (conto.indirizzo ?? "")],
    ["Gestore", (conto.gestore ?? "") + ", " + (conto.sede_gestore ?? "") + ". " + (conto.registro_imprese_gestore ?? "")],
    ["Addebito sul conto Banco BPM", docu?.mandato_sdd ? "Mandato SEPA (SDD): " + docu.mandato_sdd + " - PayPal Europe S.à r.l. et Cie, S.C.A." : "nessun addebito SDD nel mese"],
    ["Periodo", "dal 01/" + mm + "/" + anno + " al " + ultimo + "/" + mm + "/" + anno],
    ["Estratto ufficiale PayPal", uff
      ? uff.nome_file + (uff.drive_id ? " (su Drive: https://drive.google.com/file/d/" + uff.drive_id + "/view)" : "") + "\n" + (quadra
        ? "Coerente: " + righe.length + " movimenti come nell'estratto ufficiale e saldo finale = saldo iniziale + movimenti."
        : "ATTENZIONE: non coincide con l'estratto ufficiale (movimenti " + righe.length + " contro " + uff.movimenti + "): da controllare.")
      : "non ancora caricato: i movimenti vengono dalle API PayPal"],
  ];
  fg.tabella([{ t: "", w: 150 }, { t: "", w: 636 }], rif, { senzaTesta: true, boldCol0: true, fondo: undefined, size: 8 });
  fg.testo("Non è il PDF ufficiale di PayPal: è l'estratto fatto dai dati contabili del gestionale (movimenti PayPal, addebiti sul conto Banco BPM, fatture collegate). Per ogni pagamento si vede l'addebito sul conto BPM e la fattura pagata; se non c'è la fattura è scritto il motivo.", 8);

  // ── riepilogo
  fg.titolo("Riepilogo");
  const rg = (et: string, k: string) => [et, ...valute.map((v) => n2(tot[v][k]))];
  fg.tabella([{ t: "Riepilogo attività", w: 230 }, ...valute.map((v) => ({ t: v, w: 90, n: true }))], [
    ["Saldo disponibile iniziale", ...valute.map((v) => (uff && v === "EUR" ? n2(uff.saldo_iniziale) : "n.d."))],
    rg("Pagamenti ricevuti", "ric"), rg("Pagamenti inviati", "inv"), rg("Trasferimenti e addebiti", "trasfAdd"), rg("Depositi e accrediti", "dep"), rg("Tariffe", "tar"), rg("Trasferimenti (conversioni di valuta)", "trasf"),
    ["Saldo disponibile finale", ...valute.map((v) => (uff && v === "EUR" ? n2(uff.saldo_finale) : "n.d."))],
  ], { size: 8, compatta: true });

  // ── cronologia
  fg.titolo("Cronologia transazioni");
  fg.tabella([{ t: "Data e ora", w: 56 }, { t: "Descrizione", w: 80 }, { t: "Nome \\ Email", w: 92 }, { t: "Val.", w: 22 }, { t: "Lordo", w: 44, n: true }, { t: "Tariffa", w: 34, n: true }, { t: "Netto", w: 44, n: true },
    { t: "ID PayPal", w: 82 }, { t: "Addebito in banca (BPM)", w: 98 }, { t: "Fattura pagata / nota", w: 234 }], corpo);

  // ── riepiloghi finali
  fg.titolo("Fatture pagate con PayPal in questo mese: " + paid.length);
  if (paid.length) fg.tabella([{ t: "Fornitore", w: 200 }, { t: "Numero", w: 150 }, { t: "Data fattura", w: 70 }, { t: "Totale fattura", w: 100, n: true }, { t: "Pagata il", w: 70 }, { t: "Importo PayPal", w: 100, n: true }], paid, { testa: VERDE, testaTesto: rgb(0.07, 0.07, 0.07) });
  else fg.testo("Nessuna fattura collegata.");
  fg.titolo("Pagamenti di verbali e tributi PagoPA (ricevute già registrate): " + pagopaL.length);
  if (pagopaL.length) fg.tabella([{ t: "Pagato il", w: 70 }, { t: "Tramite", w: 200 }, { t: "Importo", w: 90, n: true }, { t: "Verbale, targa e conducente", w: 420 }], pagopaL, { testa: VERDE, testaTesto: rgb(0.07, 0.07, 0.07) });
  else fg.testo("Nessuno.");
  fg.titolo("Pagamenti PayPal senza fattura collegata: " + senza.length);
  if (senza.length) fg.tabella([{ t: "Pagato il", w: 70 }, { t: "A chi", w: 220 }, { t: "Importo", w: 90, n: true }, { t: "Perché senza fattura", w: 400 }], senza, { testa: GIALLO, testaTesto: rgb(0.07, 0.07, 0.07) });
  else fg.testo("Tutti i pagamenti hanno una fattura.");
  fg.y -= 6;
  fg.testo((conto.gestore ?? "") + ", " + (conto.sede_gestore ?? "") + ". " + (conto.registro_imprese_gestore ?? ""), 7.5, false, rgb(0.3, 0.3, 0.3));

  // ── piè di pagina con il numero
  const n = fg.pagine.length;
  fg.pagine.forEach((p, i) => {
    const t = fg.pulisci(titolo + " - Ceraldi Group S.r.l. - pagina " + (i + 1) + " di " + n);
    p.drawText(t, { x: M, y: M - 12, size: 7, font: fg.f, color: rgb(0.4, 0.4, 0.4) });
  });
  return await pdf.save();
}
