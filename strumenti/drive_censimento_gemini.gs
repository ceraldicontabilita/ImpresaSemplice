/**
 * CENSIMENTO DEL DRIVE DAL CONTENUTO, CON GEMINI  (ImpresaSemplice, 19/11/2026)
 *
 * Che cosa fa: apre ogni file della cartella «ImpresaSemplice», lo fa LEGGERE a Gemini
 * (il contenuto, mai il titolo: il titolo non viene nemmeno inviato), e scrive nel foglio
 * «Censimento Gemini» che documento è, in quale cartella deve stare e che nome deve avere.
 * Poi, se APPLICA è acceso, rinomina e sposta. Non cancella mai niente.
 *
 * Come si installa (una volta sola):
 *  1. script.google.com › Nuovo progetto › incolla questo file al posto di Codice.gs.
 *  2. Impostazioni progetto › Proprietà script › aggiungi GEMINI_API_KEY (chiave da aistudio.google.com/apikey).
 *  3. Esegui «prova» (legge 3 file e non tocca niente). Autorizza quando lo chiede.
 *  4. Esegui «avvia»: da lì lavora da solo ogni 10 minuti finché ha finito. «ferma» lo spegne.
 *
 * Regole che lo script rispetta:
 *  - legge solo il contenuto; il nome originale resta scritto nel foglio e nella descrizione del file;
 *  - non tocca i file già rinominati dal gestionale (finiscono con [abc123].pdf);
 *  - sposta solo in cartelle che esistono già nell'albero; se non è sicuro lascia il file dov'è
 *    e scrive «DA GUARDARE» nel foglio.
 */

const CONFIG = {
  RADICE_ID: '1rRWeRQnrHSiu1hVFtFCF_Jn_hVa1iw1G',       // cartella «ImpresaSemplice»
  MODELLO: 'gemini-2.5-flash',                          // se Google lo ritira, mettere qui il modello nuovo
  APPLICA: true,                                        // false = scrive solo il foglio, non tocca Drive
  SICUREZZA_MINIMA: 0.85,                               // sotto questa soglia non rinomina e non sposta
  MAX_BYTE: 15 * 1024 * 1024,                           // file più grandi: solo segnalati
  MINUTI_PER_GIRO: 4.5,
  // cartelle dove non entra (percorso dalla radice)
  SALTA: ['00 DA LEGGERE', '99 Copie da eliminare/Copie identiche', '99 Copie da eliminare/File metadato',
          'Lavoro sul gestionale', 'Vecchio Drive - ancora da leggere'],
  // cartelle «per anno»: Gemini sceglie la cartella madre, lo script aggiunge l'anno letto nel documento
  PER_ANNO: ['01 Fatture/Emesse', '01 Fatture/Ricevute', '01 Fatture/Estere', '02 Corrispettivi',
             '04 Tributi e contributi/F24/Modelli', '04 Tributi e contributi/F24/Quietanze',
             '04 Tributi e contributi/Dichiarazioni/770', '04 Tributi e contributi/INPS/DM10',
             '04 Tributi e contributi/Riscossione e cartelle',
             '05 Personale/Cedolini/Formato 1', '05 Personale/Cedolini/Formato 2'],
  DUBBI: '90 Da classificare/PDF',
  FOGLIO: 'Censimento Gemini',
};

const GIA_DAL_GESTIONALE = /\[[0-9a-f]{6}\]\.[A-Za-z0-9.]{2,9}$/;
const TIPI_LETTI = ['application/pdf', 'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/tiff'];
const TIPI_TESTO = ['text/xml', 'application/xml', 'text/plain', 'text/csv', 'text/html', 'message/rfc822'];

// ───────────────────────── comandi ─────────────────────────
function prova() { CONFIG.APPLICA = false; giro_(3); }
function avvia() {
  ferma();
  ScriptApp.newTrigger('giro').timeBased().everyMinutes(10).create();
  giro();
}
function ferma() { ScriptApp.getProjectTriggers().forEach(t => ScriptApp.deleteTrigger(t)); }
function ricomincia() { PropertiesService.getScriptProperties().deleteProperty('CODA'); }
function giro() { giro_(100000); }

// ───────────────────────── il giro ─────────────────────────
function giro_(massimo) {
  const lock = LockService.getScriptLock();
  if (!lock.tryLock(1000)) return;
  const inizio = Date.now();
  const props = PropertiesService.getScriptProperties();
  const foglio = foglio_();
  const fatti = giaFatti_(foglio);
  const albero = albero_();                                   // percorso → id di tutte le cartelle
  const elenco = Object.keys(albero).filter(p => p && !saltata_(p)).sort();
  let coda = JSON.parse(props.getProperty('CODA') || 'null') || elenco.slice();
  let n = 0;

  while (coda.length && n < massimo && (Date.now() - inizio) < CONFIG.MINUTI_PER_GIRO * 60000) {
    const percorso = coda[0];
    const id = albero[percorso];
    if (!id) { coda.shift(); continue; }
    const files = DriveApp.getFolderById(id).getFiles();
    let finita = true;
    while (files.hasNext()) {
      const f = files.next();
      if (fatti.has(f.getId()) || GIA_DAL_GESTIONALE.test(f.getName())) continue;
      if ((Date.now() - inizio) > CONFIG.MINUTI_PER_GIRO * 60000 || n >= massimo) { finita = false; break; }
      try { lavora_(f, percorso, albero, elenco, foglio); }
      catch (e) { foglio.appendRow([new Date(), f.getId(), f.getName(), percorso, '', '', '', '', '', 'ERRORE', String(e).slice(0, 300)]); }
      fatti.add(f.getId()); n++;
    }
    if (finita) coda.shift();
    props.setProperty('CODA', JSON.stringify(coda));
  }
  if (!coda.length) { props.deleteProperty('CODA'); if (massimo > 3) ferma(); }
  lock.releaseLock();
}

function lavora_(f, percorso, albero, elenco, foglio) {
  const mime = f.getMimeType();
  const riga = (stato, r, nota) => foglio.appendRow([new Date(), f.getId(), f.getName(), percorso,
    r ? r.tipo : '', r ? r.cartella : '', r ? r.nome : '', r ? r.data : '', r ? r.sicurezza : '', stato, nota || (r ? r.motivo : '')]);

  if (f.getSize() > CONFIG.MAX_BYTE) return riga('DA GUARDARE', null, 'file troppo grande per la lettura automatica');
  let parte;
  if (TIPI_LETTI.indexOf(mime) >= 0) parte = { inline_data: { mime_type: mime, data: Utilities.base64Encode(f.getBlob().getBytes()) } };
  else if (TIPI_TESTO.indexOf(mime) >= 0 || /\.(xml|txt|csv|eml)$/i.test(f.getName())) parte = { text: f.getBlob().getDataAsString().slice(0, 60000) };
  else if (mime.indexOf('application/vnd.google-apps.') === 0 && mime !== 'application/vnd.google-apps.folder') {
    try { parte = { inline_data: { mime_type: 'application/pdf', data: Utilities.base64Encode(f.getAs('application/pdf').getBytes()) } }; }
    catch (e) { return riga('DA GUARDARE', null, 'formato Google non convertibile'); }
  } else return riga('DA GUARDARE', null, 'formato non leggibile da Gemini: ' + mime);

  const r = chiediGemini_(parte, elenco);
  if (!r) return riga('ERRORE', null, 'Gemini non ha risposto in modo leggibile');

  // la cartella deve esistere nell'albero; per le cartelle «per anno» si aggiunge l'anno letto nel documento
  let dest = String(r.cartella || '').trim();
  if (CONFIG.PER_ANNO.indexOf(dest) >= 0) {
    const anno = /^\d{4}/.test(String(r.data || '')) ? String(r.data).slice(0, 4) : (r.anno ? String(r.anno) : '');
    dest = anno && albero[dest + '/' + anno] ? dest + '/' + anno : (albero[dest + '/senza anno'] ? dest + '/senza anno' : dest);
  }
  if (!albero[dest]) { r.motivo = 'cartella proposta inesistente (' + dest + '). ' + (r.motivo || ''); dest = CONFIG.DUBBI; r.sicurezza = 0; }
  r.cartella = dest;
  const est = (f.getName().match(/(\.[A-Za-z0-9]{2,5}(\.p7m)?)$/) || [''])[0].toLowerCase();   // l'estensione è il formato, si conserva
  r.nome = pulisci_(r.nome || r.tipo || 'Documento') + est;

  const sicuro = Number(r.sicurezza) >= CONFIG.SICUREZZA_MINIMA;
  if (!CONFIG.APPLICA) return riga(sicuro ? 'PROPOSTO' : 'DA GUARDARE', r);
  if (!sicuro) return riga('DA GUARDARE', r);

  const prima = f.getName();
  f.setDescription(('Censito dal contenuto il ' + new Date().toISOString().slice(0, 10) + '. Nome originale: ' + prima + '. Cartella prima: ' + percorso).slice(0, 900));
  if (r.nome !== prima) f.setName(r.nome);
  if (dest !== percorso) f.moveTo(DriveApp.getFolderById(albero[dest]));
  riga(dest !== percorso ? 'SPOSTATO E RINOMINATO' : 'RINOMINATO', r);
}

// ───────────────────────── Gemini ─────────────────────────
function chiediGemini_(parte, elenco) {
  const chiave = PropertiesService.getScriptProperties().getProperty('GEMINI_API_KEY');
  if (!chiave) throw new Error('manca GEMINI_API_KEY nelle proprietà dello script');
  const madri = elenco.filter(p => !/\/(\d{4}|senza anno)$/.test(p));
  const istruzioni =
    'Sei l\'archivista di una società italiana (CERALDI GROUP S.R.L., partita IVA 04523831214, bar pasticceria a Napoli). ' +
    'Leggi il CONTENUTO del documento allegato. Non conosci il nome del file e non devi immaginarlo. ' +
    'Stabilisci che documento è SOLO da quello che c\'è scritto dentro (intestazione, ente, numeri, date, importi). ' +
    'Scegli la cartella giusta ESCLUSIVAMENTE da questo elenco (copia il percorso identico):\n' + madri.join('\n') + '\n\n' +
    'Regole: fattura intestata A Ceraldi Group = ricevuta, emessa DA Ceraldi Group = emessa; ' +
    'F24 con protocollo telematico o timbro di pagamento = quietanza, altrimenti modello; ' +
    'documento intestato a una persona fisica e senza la partita IVA 04523831214 = «95 File personali»; ' +
    'se non sei sicuro o il documento non si legge usa «' + CONFIG.DUBBI + '» e sicurezza bassa. ' +
    'Il nome deve essere: «Tipo AAAA-MM-GG - soggetto - numero o protocollo - importo EUR», solo con dati letti; ' +
    'ometti i pezzi che non trovi, non inventare mai. Massimo 120 caratteri, senza estensione.';
  const corpo = {
    contents: [{ parts: [parte, { text: istruzioni }] }],
    generationConfig: {
      temperature: 0, response_mime_type: 'application/json',
      response_schema: { type: 'OBJECT', required: ['tipo', 'cartella', 'nome', 'sicurezza', 'motivo'], properties: {
        tipo: { type: 'STRING' }, cartella: { type: 'STRING' }, nome: { type: 'STRING' },
        data: { type: 'STRING', description: 'data del documento AAAA-MM-GG, vuota se non letta' },
        anno: { type: 'INTEGER' }, soggetto: { type: 'STRING' }, importo: { type: 'NUMBER' },
        sicurezza: { type: 'NUMBER', description: 'da 0 a 1' }, motivo: { type: 'STRING', description: 'le parole lette che giustificano la scelta' } } },
    },
  };
  const url = 'https://generativelanguage.googleapis.com/v1beta/models/' + CONFIG.MODELLO + ':generateContent';
  for (let tentativo = 0; tentativo < 4; tentativo++) {
    const risposta = UrlFetchApp.fetch(url, { method: 'post', contentType: 'application/json', muteHttpExceptions: true,
      headers: { 'x-goog-api-key': chiave }, payload: JSON.stringify(corpo) });
    const codice = risposta.getResponseCode();
    if (codice === 200) {
      try { return JSON.parse(JSON.parse(risposta.getContentText()).candidates[0].content.parts[0].text); }
      catch (e) { return null; }
    }
    if (codice === 429 || codice >= 500) { Utilities.sleep(8000 * (tentativo + 1)); continue; }   // troppe richieste: aspetta
    throw new Error('Gemini ' + codice + ': ' + risposta.getContentText().slice(0, 200));
  }
  throw new Error('Gemini occupato: riprovo al prossimo giro');
}

// ───────────────────────── servizi ─────────────────────────
function albero_() {
  const mappa = {};
  const visita = (cartella, percorso) => {
    mappa[percorso] = cartella.getId();
    if (percorso && saltata_(percorso)) return;
    const figli = cartella.getFolders();
    while (figli.hasNext()) { const c = figli.next(); visita(c, percorso ? percorso + '/' + c.getName() : c.getName()); }
  };
  visita(DriveApp.getFolderById(CONFIG.RADICE_ID), '');
  return mappa;
}
function saltata_(p) { return CONFIG.SALTA.some(s => p === s || p.indexOf(s + '/') === 0) || /\((vuota|vecchia)/.test(p); }
function pulisci_(t) { return String(t).replace(/[\\\/:*?"<>|\r\n\t]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 120); }
function foglio_() {
  const props = PropertiesService.getScriptProperties();
  let ss = props.getProperty('FOGLIO_ID') ? SpreadsheetApp.openById(props.getProperty('FOGLIO_ID')) : null;
  if (!ss) { ss = SpreadsheetApp.create(CONFIG.FOGLIO); props.setProperty('FOGLIO_ID', ss.getId()); }
  const f = ss.getSheets()[0];
  if (f.getLastRow() === 0) f.appendRow(['Quando', 'Id file', 'Nome originale', 'Cartella prima', 'Tipo letto', 'Cartella giusta', 'Nome nuovo', 'Data documento', 'Sicurezza', 'Stato', 'Motivo (parole lette)']);
  return f;
}
function giaFatti_(f) {
  const n = f.getLastRow();
  return new Set(n > 1 ? f.getRange(2, 2, n - 1, 1).getValues().map(r => r[0]) : []);
}
