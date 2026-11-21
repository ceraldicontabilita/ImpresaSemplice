# Regola dello spazio nelle pagine

Data: 21/11/2026. Richiesta del titolare (reclamo ripetuto): «per arrivare ai dati bisogna scorrere un monitor intero».
Questa regola dà **misure**, non consigli. Ogni numero qui sotto viene da una misura in Chromium (Playwright), non da una stima.

Il blocco CSS pronto da incollare è in `docs/REGOLA_SPAZIO_PAGINE.css.txt` (solo testo, non è ancora dentro `public/index.html`).

## 0. La regola in 8 righe

1. **Sopra i dati al massimo 5 cm (189 px CSS) a 1600x900**, contati dal bordo basso della barra alta fino alla prima riga di dati.
2. Barra alta 56 px. Testata (briciole + titolo + «Come si legge») **su una riga sola**, 32 px.
3. **Una sola barra comandi** (viste e filtri sulla stessa riga), 46 px. Una sola striscia di cifre, 48 px (max 56).
4. Intestazione di tabella 30 px. Righe di tabella 33 px (da 32 a 36).
5. Ogni spiegazione sta dietro «Come si legge», nella riga del titolo. Niente paragrafi grigi sopra i dati.
6. Niente titolo che ripete il nome della pagina. Niente riquadro dentro riquadro. Caselle da spuntare da 16 px.
7. Quello che non è un dato (modulo per inserire, carica file, avvisi lunghi) va **sotto i dati** o dentro un riquadro chiuso.
8. Telefono: barra alta 53 px, **sopra i dati al massimo 250 px (6,6 cm)**, ogni scheda-riga al massimo 5 righe di testo (circa 120 px).

## 1. Com'era (misure di oggi, 1600x900)

Misurato con righe finte (8 per tabella) su 18 pagine. «Sopra i dati» = dal bordo basso della barra alta alla prima riga di dati.

- «Registro assegni»: **744 px** sopra i dati. 5 caselle da spuntare giganti (40 px alte, 57-104 px larghe). Il primo dato è a y = 812 su 900: oltre il 90% dello schermo.
- «Carte personali»: **413 px**. Un titolo `h2` che ripete «Carte personali», tre cifre alte 86 px, un `h3` «Per persona».
- Barra alta 68 px, briciole 18 px + 16 di margine, area 12 px + 9, titolo 24 px: la testata da sola è 140 px (misurata: la tabella parte a y = 207 su 900).
- Il bottone «Come si legge» è su una riga propria da 34 px (+ 10 di margini) in quasi ogni pagina.
- Il pannello `#p-*` è un riquadro (bordo, 16 px di imbottitura) che contiene altri riquadri (`.card`, `.inv`, `.tot`).
- Righe di tabella da 45-83 px (celle spezzate in «emess/o», «10/11/20 26» per via di `overflow-wrap:anywhere`).

## 2. Il budget verticale (PC, 1600x900)

1 cm = 37,8 px CSS. I valori sono i **massimi**: una fascia può essere più bassa, mai più alta.

| Fascia | px CSS | cm | Misurato con la regola |
|---|---|---|---|
| Barra alta (fissa, fuori dal conto dei 5 cm) | 56 | 1,5 | 56 (prima 68) |
| Margine sopra la testata | 8 | 0,2 | 8 (prima 26-30) |
| **Testata**: briciole + titolo + descrizione breve + «Come si legge», una riga | 32 | 0,85 | 32 (prima 140 + 44 del bottone) |
| Spazio | 8 | 0,2 | 8 |
| **Barra comandi**: viste/schede + filtri, una riga; campi 30 px, etichetta 14 + 2 | 46 | 1,2 | 46 |
| Spazio | 8 | 0,2 | 8 |
| **Cifre riassuntive**: una striscia sola | 48 (max 56) | 1,3 | 48 (prima 86) |
| Spazio | 8 | 0,2 | 8 |
| **Intestazione tabella** | 30 | 0,8 | 29 (prima 38) |
| **Totale sopra i dati** | **188** | **4,97** | |
| Riga di tabella (dopo il totale) | 33 (32-36) | 0,87 | 33 (prima 45-71) |

Conseguenze:

- Una pagina con testata + cifre + tabella (nessun filtro) ha i dati a **134 px** (3,5 cm).
- Una pagina con testata + barra comandi + cifre + tabella ha i dati a **188 px**. È il massimo.
- **Non entrano due barre comandi** (per esempio schede + filtri su due righe) più le cifre. Se servono, vanno sulla stessa riga (si veda il punto 7).
- Tutto il resto (modulo di inserimento, carica file, avvisi lunghi, note) **non conta come «sopra i dati»: va sotto** o in un riquadro chiuso.
- Schermo 1280x720: stesse misure in px. I dati partono allo stesso punto (le pagine con meno filtri non cambiano).

## 3. Regole concrete (PC)

1. **Una riga per briciole, area e titolo.** «Gestionale › Cassa, banca e pagamenti › **Registro assegni**». L'etichetta d'area in maiuscolo (`.gc-testata .area`) sparisce: è già nelle briciole. Titolo `h1` 20 px, riga 32 px.
2. **Descrizioni dietro «Come si legge».** Il bottone sta **nella stessa riga del titolo, a destra**. Il testo aperto resta dentro il pannello. Una descrizione breve (una riga) sta in grigio dopo il titolo, con i puntini se è lunga.
3. **Filtri su una sola riga**, a griglia: `grid-template-columns:repeat(auto-fit,minmax(120px,1fr))`. Etichetta 12 px sopra il campo. Campi alti 30 px. Se non entrano, i filtri meno usati vanno dietro «Altri filtri» (chiuso).
4. **Caselle da spuntare e pulsanti radio a dimensione naturale (16 px)**, con il testo a destra, in riga. Mai `width:100%` (la regola base `input{width:100%;min-height:40px}` si applicava anche a loro).
5. **Cifre riassuntive in una striscia sola**, alta 48 px (max 56): etichetta 11 px, valore 18 px. Massimo 6 cifre. Se sono di più, le altre vanno nella tabella.
6. **Imbottitura dei riquadri 12 px** (prima 14-20). Spazio fra blocchi 8 px.
7. **Viste (schede interne) e filtri sulla stessa riga.** Le schede interne sono alte 28 px. Se due righe di schede ripetono il menu a sinistra (come in HR «Pannello di controllo»), si tolgono.
8. **Righe di tabella 32-36 px, intestazione 30 px.** Imbottitura cella 7 px / 12 px, testo 13 px. Le parole non si spezzano in mezzo: la tabella scorre di lato nel suo riquadro, non si spezza «emess/o».
9. **Niente `h2` che ripete il titolo della pagina** (oggi 9 pannelli, controllati uno per uno: Carte personali, Estratti, Posta da leggere, Pacchetto commercialista, Ritenute, Calendario, Da dove arrivano i dati, Mittenti email, Da fare oggi). I titoli di sezione interni sono `h3` da 13 px.
10. **Niente riquadro dentro riquadro.** Il pannello della pagina non è un riquadro. Un riquadro che contiene solo campi e bottoni (una barra comandi) non ha bordo né sfondo.
11. **Quello che non è un dato va sotto i dati**: moduli «Nuovo…», «Carica…», «Genera…», avvisi di sistema, note. Sopra i dati restano solo: testata, barra comandi, cifre.
12. **Una pagina deve stare, per quanto possibile, in una schermata** (900 px). Le pagine «cruscotto» (Cassa, Riconciliazione, Dashboard, Le stanze) già ci stanno. Le liste lunghe scorrono, ma la prima riga e le prime 8-10 righe sono nella prima schermata.

## 4. Telefono (390x844)

1 cm = 37,8 px anche sul telefono. Qui contano i 44 px del tocco: campi e bottoni restano a 44 px (regola già in vigore).

| Fascia | px CSS | cm | Misurato |
|---|---|---|---|
| Barra alta, una riga (menu, indietro, marchio, 5 aree che scorrono, Esci) | 53 | 1,4 | 53 (prima 108, a due righe) |
| Pillole delle pagine della sezione | 34 + 4 | 1,0 | |
| Testata: titolo + «Come si legge» sulla stessa riga (senza briciole) | 40 + 6 | 1,2 | 40 |
| Filtri: una riga da 2 campi (14 + 2 + 44) + riga «Altri filtri» chiusa | 60 + 36 | 2,5 | oggi non c'è «Altri filtri» |
| Cifre: striscia che scorre di lato, 52 px | 52 + 6 | 1,5 | 52 |
| **Totale sopra i dati** | **≤ 250** | **6,6** | |
| Scheda-riga di tabella | ≤ 120 (5 righe di testo) | 3,2 | 94-200 |

Regole:

- Briciole nascoste (c'è il tasto «Indietro»).
- Etichetta d'area nascosta. Descrizione breve nascosta: resta nel «Come si legge».
- Filtri a due colonne. **Mai più di una riga di campi visibile**: gli altri dietro «Filtri».
- Cifre in una striscia che scorre di lato, non una sopra l'altra.
- Ogni riga di tabella diventa una scheda. Una cella vuota non si mostra. Servono **al massimo 5 campi per scheda**: gli altri dietro «Mostra tutto» (richiede una modifica al JS, si veda il punto 7).
- Spunte a 20 px con riga da 36 px.
- Il bottone «Come si legge» sta a destra del titolo, 36 px.

## 5. Come si controlla

Lo script sotto apre il gestionale con un finto database (8 righe inventate per ogni tabella) e misura, per 12 pagine: la barra alta, i px **sopra i dati**, la riga di intestazione, l'altezza di una riga, quante schermate è alta la pagina, le caselle giganti e lo scorrimento di lato.

Prova: `node controlla.js 1600 900` (com'è) e `node controlla.js 1600 900 regola.css` (con il blocco CSS). Provare anche `1280 720` e `390 844`. Il server di prova è `python3 -m http.server 8790` dentro `public`. Playwright è già disponibile (`require('playwright')`).

Obiettivo a 1600x900: nessuna pagina con «sopra i dati» oltre 189 px, nessuna casella grande, nessuno scorrimento di lato. Oggi, con il solo CSS, ci sono 5 pagine su 12 sotto i 189 px (si veda il punto 6).

```js
// controlla.js — misura lo spazio sopra i dati (uso: node controlla.js 1600 900 [file.css])
const { chromium } = require('playwright'); const fs = require('fs');
const [W, H, CSS] = [Number(process.argv[2] || 1600), Number(process.argv[3] || 900), process.argv[4]];
const URL = process.env.URL || 'http://localhost:8790/index.html';
const PAGINE = [['s3/registro-assegni', 'assegniregistro'], ['s3/cartepers', 'cartepers'], ['s2/fatture', 'fatture'], ['s3/registrazioni', 'primanota'],
  ['s3/estratti-tutti', 'estrattitutti'], ['s11/anagrafica', 'dipendenti'], ['s12/cedolini', 'cedolini'], ['s3/conti', 'banca'], ['s2/corrispettivi', 'corrispettivi'],
  ['s6/f24', 'f24'], ['s12/fascicolo-paghe', 'fascpaghe'], ['s14/magazzino', 'magazzino']];
const STUB = `
window.__sessione = { user: { email: 'x@y.it' } };
const gen = (k, i) => /^(id|.*_id)$/.test(k) ? 'id' + i : /(data|_at$|^dal$|^al$|scadenza|periodo)/i.test(k) ? '2026-11-' + String(10 + i) : /(importo|totale|saldo|entrata|uscita|imponibile|netto|costo|prezzo|quantita|valore|dare|avere|rata)/i.test(k) ? 1234.5 + i : /(stato|tipo|natura)/i.test(k) ? 'emesso' : /(foto|url|path|link|file)/i.test(k) ? null : 'Voce ' + (i + 1);
const riga = (i) => new Proxy({}, { get: (t, k) => (typeof k === 'symbol' ? undefined : gen(String(k), i)), has: () => true });
const righe = () => Array.from({ length: 8 }, (_, i) => riga(i));
const DATI = { fatture_mesi: [{ mese: '2026-11', verso: 'ricevuta', fatture: 8, totale: 1000, imponibile: 800, imposta: 200 }],
  fatture_elenco: Array.from({ length: 8 }, (_, i) => ({ id: i + 1, verso: 'ricevuta', data: '2026-11-1' + i, numero: 'FT/' + i, denominazione: 'Fornitore ' + i, importo: 100 + i, totale_scritto: true })),
  cedolini_elenco: Array.from({ length: 16 }, (_, i) => ({ id: 'c' + i, nominativo: 'ROSSI ' + (i % 8), codice_fiscale: 'CF' + (i % 8), anno: 2026, mese: 1 + (i >> 3), tipo: 'mensile', netto: 1200 })) };
const mk = (t) => { const q = {}; ['select','eq','neq','in','is','not','ilike','like','gte','lte','gt','lt','order','limit','range','or','filter','contains','match','insert','update','upsert','delete'].forEach((m) => { q[m] = () => q; });
  q.maybeSingle = q.single = () => Promise.resolve({ data: riga(0), error: null }); q.then = (res, rej) => Promise.resolve({ data: DATI[t] || righe(), error: null }).then(res, rej); return q; };
window.supabase = { createClient: () => ({ auth: { getUser: async () => ({ data: { user: { id: 'u1', email: 'x@y.it' } }, error: null }), onAuthStateChange: (f) => { setTimeout(() => f('SIGNED_IN', window.__sessione), 30); return { data: { subscription: { unsubscribe() {} } } }; }, getSession: async () => ({ data: { session: window.__sessione } }), signOut: async () => ({}) },
  from: mk, rpc: async () => ({ data: righe(), error: null }), storage: { from: () => ({ list: async () => ({ data: [], error: null }), createSignedUrl: async () => ({ data: { signedUrl: 'about:blank' }, error: null }) }) }, functions: { invoke: async () => ({ data: null, error: null }) } }) };`;
const MISURA = (pn) => {
  const e = document.getElementById('p-' + pn); if (!e || e.hidden) return null;
  const vis = (x) => { const r = x.getBoundingClientRect(); return r.width > 0 && r.height > 0; };
  const y = (x) => Math.round(x.getBoundingClientRect().top + scrollY);
  const barra = Math.round(document.getElementById('barra').getBoundingClientRect().height);
  const dato = [...e.querySelectorAll('table tbody tr:not(.gc-gruppo):not(.gc-det), [id$="lista"] .inv, [id$="corpo"] .inv, .hr-card')].filter(vis)[0];
  const th = [...e.querySelectorAll('thead th')].filter(vis)[0]; const d = document.documentElement;
  return { barra, sopra: dato ? y(dato) - barra : null, intestazione: th ? y(th) - barra : null, riga: dato && dato.tagName === 'TR' ? Math.round(dato.getBoundingClientRect().height) : null,
    schermi: +(d.scrollHeight / innerHeight).toFixed(2), checkGrandi: [...e.querySelectorAll('input[type=checkbox],input[type=radio]')].filter((i) => i.getBoundingClientRect().width > 30).length, scorreDiLato: d.scrollWidth - d.clientWidth > 2 };
};
(async () => {
  const b = await chromium.launch(); const p = await (await b.newContext({ viewport: { width: W, height: H } })).newPage();
  await p.route(/supabase-js|supabase\.min|@supabase/, (r) => r.fulfill({ contentType: 'application/javascript', body: STUB }));
  await p.route(/functions\/v1\//, (r) => r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: '{}' }));
  await p.goto(URL, { waitUntil: 'domcontentloaded' }); await p.waitForTimeout(1500);
  if (CSS) await p.addStyleTag({ content: fs.readFileSync(CSS, 'utf8') });
  console.log('pagina'.padEnd(24), 'barra  sopra i dati  intest.  riga  schermi  check grandi  scorre di lato');
  for (const [hash, pn] of PAGINE) {
    await p.evaluate((h) => { location.hash = '#/' + h; }, hash); await p.waitForTimeout(700);
    const m = await p.evaluate(MISURA, pn); if (!m) { console.log(hash.padEnd(24), 'pannello non mostrato'); continue; }
    console.log(hash.padEnd(24), String(m.barra).padStart(5), String(m.sopra).padStart(13), String(m.intestazione).padStart(8), String(m.riga).padStart(5), String(m.schermi).padStart(8), String(m.checkGrandi).padStart(13), String(m.scorreDiLato).padStart(14)); }
  await b.close(); })();
```

Con il database vero (non il finto) la stessa funzione `MISURA` si può incollare nella console del browser a pagina aperta: `MISURA("cartepers")` (nome del pannello senza `p-`).

## 6. Risultati provati con il blocco CSS (Chromium)

«Sopra i dati» in px CSS dal bordo basso della barra alta alla prima riga di dati. Righe finte (8 per tabella).

### 1600x900

| Pagina | Prima | Dopo | Prima riga (y) | Riga tabella | Schermate (altezza pagina) |
|---|---|---|---|---|---|
| Registro assegni | 744 | **286** | 812 → 342 | 83 → 51 | 1,73 → 1,03 |
| Carte personali | 413 | **171** | 481 → 227 | 46 → 33 | 2,38 → 1,61 |
| Fatture | 566 | 312 | 634 → 368 | 46 → 33 | 1,31 → 1 |
| Prima nota | 492 | 230 | 560 → 286 | 45 → 33 | 1,62 → 1,09 |
| Estratti | 642 | 331 | 710 → 387 | 71 → 49 | 1 → 1 |
| Anagrafica | 283 | **120** | 351 → 176 | schede da 163 → 115 | 2,0 → 1,32 |
| Paghe (netti) | 276 | **120** | 344 → 176 | 35 → 35 | 1 → 1 |
| Conti | 237 | **86** | 305 → 142 | 48 → 36 | 1 → 1 |
| Corrispettivi | 340 | **142** | 408 → 198 | 46 → 33 | 1 → 1 |
| Bonifici | 547 | 225 | (intestazione 615 → 281) | | 1 → 1 |
| F24 | 434 | 210 | 502 → 266 | 46 → 33 | 1,06 → 1 |
| Fascicolo paghe | 592 | 237 | 660 → 293 | 71 → 41 | 1,46 → 1 |
| Magazzino | 590 | 378 | 658 → 434 | 71 → 41 | 1,46 → 1 |
| Assegni | 613 | 374 | 681 → 430 | 71 → 41 | 2,08 → 1,35 |

- Barra alta: 68 → 56 px in tutte. Caselle giganti: 8 → 0. Scorrimento di lato: nessuno, prima e dopo.
- Con il solo CSS **5 pagine su 14 sono già sotto i 189 px** (Carte personali, Anagrafica, Paghe, Conti, Corrispettivi) e altre 4 sono tra 210 e 237 (F24, Bonifici, Prima nota, Fascicolo paghe).
- Le altre restano sopra perché hanno **moduli e note sopra la tabella**: il CSS non li sposta (punto 7).
- Su 1280x720 i numeri sono uguali, tranne Registro assegni (340: le spunte vanno a capo), Fatture (330) ed Estratti (348).

### 390x844 (telefono)

| Pagina | Barra alta | Sopra i dati prima → dopo | Scheda-riga prima → dopo | Schermate |
|---|---|---|---|---|
| Carte personali | 108 → 53 | 659 → **193** | 270 → 119 | 10,5 → 4,96 |
| Conti | 108 → 53 | 278 → **93** | 371 → 147 | 4,14 → 1,68 |
| Corrispettivi | 108 → 53 | 664 → **151** | 370 → 162 | 4,58 → 1,89 |
| Paghe (netti) | 108 → 53 | 440 → **234** | 38 → 38 | 1,22 → 1 |
| F24 | 108 → 53 | 568 → **250** | 216 → 94 | 3,02 → 1,37 |
| Anagrafica | 108 → 53 | 504 → 292 | | 3,52 → 3,16 |
| Prima nota | 108 → 53 | 909 → 323 | 320 → 141 | 5,05 → 2,44 |
| Fatture | 108 → 53 | 965 → 417 | 265 → 98 | 4,58 → 1,84 |
| Registro assegni | 108 → 53 | **1738 → 743** | 838 → 370 | 10,28 → 4,55 |

Il Registro assegni su telefono resta alto: 9 filtri e 5 spunte in colonna (serve «Filtri» chiuso, punto 7).

### Tutte le pagine del menu (125 pannelli, righe finte)

Prova con il blocco CSS su tutte le pagine che hanno un pannello. Per 81 (PC) e 75 (telefono) si è trovata una prima riga di dati; le altre sono cruscotti o moduli senza elenco.

| Misura | Prima | Dopo |
|---|---|---|
| PC 1600x900: mediana «sopra i dati» | 436 px | **219 px** |
| PC: pagine entro 189 px (5 cm) | 0 | **29** |
| PC: pagine entro 250 px | 4 | 54 |
| PC: pagine oltre 400 px | 51 | 1 (massimo 442; prima 794) |
| Telefono 390x844: mediana «sopra i dati» | 749 px | **277 px** |
| Telefono: pagine entro 250 px | 0 | 30 |
| Telefono: pagine oltre 400 px | 69 | 16 (massimo 803; prima 1738) |
| Telefono: altezza mediana della pagina | 3,14 schermate | 1,55 |
| Caselle giganti | 8 | 0 |
| Pagine con scorrimento di lato nuovo | | **nessuna** |
| Pagine che peggiorano | | **nessuna** |

Il blocco CSS non provoca errori JavaScript. La prova con il finto database non verifica il significato dei dati.

## 7. Cosa il solo CSS non risolve (da fare in JS/HTML)

Le righe sono approssimate (`public/index.html` di 10362 righe al 21/11/2026).

| Pannello | Righe | Cosa sposta i dati in basso | Cosa fare |
|---|---|---|---|
| `#p-assegniregistro` | HTML ~1639; JS `skTabs("rg-tabs"…)` ~6311 | viste, «Emetti un assegno», 9 filtri, 5 spunte, «Azzera» su 3-4 righe (CSS: 286) | una barra comandi: viste + 5 filtri principali + «Altri filtri» + «Emetti» come bottone; telefono: «Filtri» chiuso |
| `#p-fatture` | HTML ~954-975, `.forn-banner` ~893/973 | schede Ricevute/Emesse + mese/ricerca (2 righe), `details#fc-box` «Carica fatture XML», banner fornitori (CSS: 312) | schede, mese e ricerca su una riga; carica XML e banner sotto la tabella |
| `#p-assegni` | HTML ~1029-1060, JS `caricaAssegni` ~7073 | `p#as-nota` (35 px), «Nuovo carnet», «Assegni da compilare», «Registra un solo assegno» **prima** della tabella (CSS: 374) | moduli sotto la tabella o in riquadri chiusi; nota dentro «Come si legge» |
| `#p-estrattitutti` | JS `caricaEstrattiTutti` ~3719-3735 | riquadro «Genera estratto conto PayPal» 116 px sopra l'elenco (CSS: 331) | riquadro chiuso o sotto l'elenco |
| `#p-magazzino` | HTML ~1323-1340 | riquadro «Tre azioni, non confonderle» 108 px + ricerca + filtri (CSS: 378) | testo dentro «Come si legge»; ricerca e filtri su una riga con le schede |
| `#p-fatture`, `#p-dapagare`, `#p-primanota`, `#p-f24` | HTML ~954, ~1791, ~1062, ~829 | campi su righe separate (anno, ricerca, cifre) | anno + ricerca + cifre su una riga |
| `#p-bonifici`, `#p-fascpaghe` | HTML ~1689, ~1492; JS ~5551, ~4291 | schede interne (4-7 bottoni) e filtri su righe diverse | schede e filtri su una riga |
| `#p-hrcontrolli` (13 pagine HR) | JS `hc-corpo` | due righe di schede da 28 px che ripetono il menu a sinistra | non disegnarle su PC |
| tutte | JS `nascondiSpiegazioni` ~10278 | nasconde solo i paragrafi lunghi (90 caratteri o più): i brevi restano da 18 px + margini sopra i dati | metti nel «Come si legge» **ogni** `p.muted` che sta prima dei dati; inserisci il bottone nella testata, non in cima al pannello (oggi il CSS lo porta sulla riga del titolo con `position:absolute`) |
| tutte | JS `disegnaTestata` ~9361, `scheda()` ~9490 | briciole e testata sono due elementi; l'area è scritta due volte | costruire un solo elemento `#testata` (briciole + titolo + bottone). Il CSS oggi lo simula con una griglia su `#v-elenco` |
| tutte le tabelle su telefono | JS `tabellaGC` ~2085 | ogni scheda-riga mostra **tutte** le colonne: 94-370 px | `data-p` su ogni colonna (1 = sempre, 2 = solo con «Mostra tutto»): al massimo 5 campi per scheda |
| tutte | attributi `style` nell'HTML | `summary` con `min-height:44px` scritto nell'attributo (HTML ~967, JS ~3173, ~3243, ~4541): il CSS deve usare `!important` | sostituire con una classe |
| `#p-oggi`, `#p-postaleggere`, `#p-pacchetto`, `#p-ritenute`, `#p-calendario`, `#p-fonti`, `#p-mittenti`, `#p-cartepers`, `#p-estrattitutti` | HTML (primo `h2` del pannello) | `h2` che ripete il titolo | togliere il `h2`; il CSS lo nasconde già con `> h2:first-of-type` |

## 8. Errori trovati durante la prova (non sono di spazio, ma vanno corretti)

Sono **id duplicati** nell'HTML. Il codice usa `getElementById`, che prende il primo: la pagina scrive nel pannello sbagliato, nascosto. Provato in Chromium con il finto database.

- `id="dp-lista"` sta in `#p-dipendenti` (HTML ~1489) e in `#p-dapagare` (~1795). **«Da pagare» scrive la sua tabella dentro il pannello di Anagrafica, che è nascosto: la pagina «Da pagare» appare senza elenco.**
- `id="pp-corpo"` sta in `#p-pagopa` (~1611) e in `#p-paypal` (~1677). **«PayPal» scrive nel pannello di PagoPA: la pagina PayPal appare vuota.**
- `id="b-indietro"` sta nella barra alta (~769) e in un'altra vista (~1897).

## 9. Come applicare

1. Incolla `docs/REGOLA_SPAZIO_PAGINE.css.txt` in fondo agli stili di `public/index.html` (dopo il blocco «CARNET E ASSEGNI», prima di `</style>`).
2. Ricarica con Ctrl+F5 e passa le 12 pagine con `controlla.js`.
3. Poi fai le modifiche al JS/HTML del punto 7, una pagina alla volta. Ogni volta che si sposta qualcosa, ricontrolla con lo script: la regola è rispettata solo se «sopra i dati» è ≤ 189 px a 1600x900 (≤ 250 px a 390x844).
4. Quando una pagina nuova ha una testata propria, non aggiungere paragrafi o moduli sopra la tabella: vanno dietro «Come si legge» o sotto i dati.

Nota sul CSS: contiene un blocco «PAGINE CAMPIONE» per il Registro assegni (spunte e «Emetti un assegno» sulla stessa riga delle viste). Si può togliere appena il JS avrà la barra comandi unica.
