import { getDocumentProxy } from "npm:unpdf@0.12.1";
import { normalizza, type Riga } from "../movimenti-online-drive/lettore.ts";

const DATA = /^\d{2}\/\d{2}\/\d{4}$/;
const IMPORTO = /^-?(?:\d{1,3}(?:\.\d{3})+|\d+),\d{2}$/;
const compatto = (t: string) => t.replace(/\s+/g, "");
function iso(t: string): string {
  if (!DATA.test(t)) throw new Error("Data illeggibile nella lista BPM.");
  const [g, m, a] = t.split("/");
  const valore = `${a}-${m}-${g}`;
  const d = new Date(valore + "T00:00:00Z");
  if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== valore) throw new Error("Data non valida nella lista BPM.");
  return valore;
}
function importo(t: string): number {
  if (!IMPORTO.test(t)) throw new Error("Importo illeggibile nella lista BPM.");
  return Number(t.replace(/\./g, "").replace(",", "."));
}

type Elemento = { x: number; y: number; testo: string };
export function leggiListaBpm(pagine: Elemento[][]) {
  function linee(elementi: Elemento[]) {
    const gruppi: { y: number; celle: Elemento[] }[] = [];
    for (const e of [...elementi].sort((a, b) => b.y - a.y || a.x - b.x)) {
      const ultima = gruppi.at(-1);
      if (ultima && ultima.y - e.y <= 2.3) ultima.celle.push(e);
      else gruppi.push({ y: e.y, celle: [e] });
    }
    return gruppi.map((r) => ({y: r.y, celle: r.celle.sort((a, b) => a.x - b.x)}));
  }
  const testo = (elementi: Elemento[]) => elementi.map((e) => e.testo.trim()).filter(Boolean).join(" ");
  const prima = linee(pagine[0] ?? []).map((r) => testo(r.celle)).join(" ");
  if (!/Saldo e movimenti C\/C\s*[-–]\s*On\s*line/i.test(prima) || !/BANCO\s+BPM/i.test(prima)) {
    throw new Error("Scegli il PDF «Saldo e movimenti C/C - On line» di Banco BPM.");
  }
  const iban = prima.match(/\bIBAN\s*:\s*(IT\d{2}[A-Z]\d{10}[A-Z\d]{12})\b/i)?.[1]?.toUpperCase();
  const saldo = prima.match(/\bSaldo contabile\s*:\s*(-?[\d.]+,\d{2})\s*EUR\b/i)?.[1];
  const periodo = prima.match(/Tipo movimento\s*:\s*Tutti\s*[-–]\s*Data da\s*:\s*(\d{2}\/\d{2}\/\d{4})\s*[-–]\s*Data a\s*:\s*(\d{2}\/\d{2}\/\d{4})/i);
  if (!iban || !saldo || !periodo) throw new Error("Servono IBAN, saldo contabile e una lista con il filtro «Tutti».");
  const dal = iso(periodo[1]), al = iso(periodo[2]);
  const righe: Riga[] = [];
  for (const pagina of pagine) {
    let ultima: Riga | null = null;
    let ultimoY = 0;
    for (const r of linee(pagina)) {
      const colonna = (da: number, a: number) => testo(r.celle.filter((e) => e.x >= da && e.x < a));
      const dc = compatto(colonna(15, 70));
      const dv = compatto(colonna(70, 145));
      const descr = colonna(326, 580);
      if (DATA.test(dc)) {
        const imp = compatto(colonna(145, 232));
        const causale = compatto(colonna(276, 326));
        if (!DATA.test(dv) || !IMPORTO.test(imp) || compatto(colonna(232, 276)) !== "EUR" || !causale || !descr) {
          throw new Error("Una riga bancaria è incompleta. Scarica di nuovo il PDF da Banco BPM.");
        }
        ultima = { dc: iso(dc), dv: iso(dv), imp: importo(imp), descr };
        if (ultima.dc < dal || ultima.dc > al) throw new Error("Una data contabile è fuori dal periodo dichiarato dal PDF.");
        righe.push(ultima);
        ultimoY = r.y;
      } else if (ultima && !dc && !dv && descr && ultimoY - r.y <= 15 && !colonna(145, 326)) {
        ultima.descr += " " + descr;
        ultimoY = r.y;
      } else {
        ultima = null;
      }
    }
  }
  if (!righe.length) throw new Error("Il PDF non contiene movimenti leggibili.");
  for (const r of righe) r.descr = normalizza(r.descr);
  return { iban, saldo: importo(saldo), dal, al, righe };
}

export async function leggiPdfBpm(bytes: Uint8Array) {
  const pdf = await getDocumentProxy(bytes);
  try {
    if (pdf.numPages > 150) throw new Error("Scegli un PDF con al massimo 150 pagine.");
    const pagine: Elemento[][] = [];
    for (let n = 1; n <= pdf.numPages; n++) {
      const pagina = await pdf.getPage(n);
      const scala = 842 / pagina.getViewport({ scale: 1 }).width;
      const t = await pagina.getTextContent();
      pagine.push(t.items.filter((e) => "str" in e && e.str.trim()).map((e) => {
        if (!("str" in e)) throw new Error("Riga illeggibile nel PDF.");
        return { x: e.transform[4] * scala, y: e.transform[5] * scala, testo: e.str };
      }));
      pagina.cleanup();
    }
    return leggiListaBpm(pagine);
  } finally { await pdf.destroy(); }
}
