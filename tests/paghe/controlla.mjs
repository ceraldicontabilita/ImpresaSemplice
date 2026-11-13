// Prova della regola del netto sui dati sintetici: netto = competenze − trattenute, al centesimo.
// Esito: 0 se tutto torna, 1 se una riga non torna. Non tocca il database.
import { readFileSync } from "node:fs";

const dati = JSON.parse(readFileSync(new URL("./cedolini_sintetici.json", import.meta.url), "utf8"));
const cents = (x) => Math.round(Number(x) * 100);
let errori = 0;
for (const r of dati.righe) {
  const atteso = cents(r.totale_competenze) - cents(r.totale_trattenute);
  if (atteso !== cents(r.netto)) {
    errori++;
    console.log(`NON TORNA ${r.dipendente} ${r.anno}-${String(r.mese_n).padStart(2, "0")}: atteso ${atteso / 100}, letto ${r.netto}`);
  }
}
console.log(`righe: ${dati.righe.length}, errori: ${errori}`);
process.exit(errori ? 1 : 0);
