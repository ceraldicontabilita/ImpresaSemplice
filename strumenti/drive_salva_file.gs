/* CERALDI — script Drive del gestionale (Google Apps Script), versione 2 (21/11/2026)
   Da installare nell'account ceraldicontabilita@gmail.com (proprietario delle cartelle di Drive). Sostituisce la versione 1 (solo «salva file»).
   Cosa fa, su richiesta del gestionale (chiamata con la chiave TOKEN):
     · salva    (predefinita) crea un file nella cartella indicata; se esiste già un file con lo stesso nome restituisce quello;
     · cestina  sposta un file nel CESTINO di Drive (recuperabile 30 giorni; non cancella mai per sempre);
     · ripristina riporta fuori dal cestino un file cestinato (23/11/2026);
     · sposta   mette un file in un'altra cartella;
     · rinomina cambia il nome di un file.
   Non legge la posta e non legge il contenuto dei file. Non lavora su cartelle: solo su file. La chiave vera si incolla solo nello script su Google (nel deposito c'è il segnaposto). */

const TOKEN = 'INCOLLA_QUI_LA_CHIAVE';

function doPost(e) {
  try {
    const d = JSON.parse(e.postData.contents);
    if (!d.token || d.token !== TOKEN) return risposta({ ok: false, errore: 'non autorizzato' });
    const azione = d.azione || 'salva';
    if (azione === 'salva') return salva(d);
    if (!d.id) return risposta({ ok: false, errore: 'serve id' });
    const f = DriveApp.getFileById(d.id);
    if (azione === 'cestina') { f.setTrashed(true); return risposta({ ok: true, id: d.id, nome: f.getName(), cestinato: true }); }
    if (azione === 'ripristina') { f.setTrashed(false); return risposta({ ok: true, id: d.id, nome: f.getName(), ripristinato: true }); }
    if (azione === 'sposta') {
      if (!d.cartella) return risposta({ ok: false, errore: 'serve cartella' });
      f.moveTo(DriveApp.getFolderById(d.cartella)); return risposta({ ok: true, id: d.id, spostato: true });
    }
    if (azione === 'rinomina') {
      if (!d.nome) return risposta({ ok: false, errore: 'serve nome' });
      f.setName(d.nome); return risposta({ ok: true, id: d.id, nome: d.nome });
    }
    return risposta({ ok: false, errore: 'azione sconosciuta' });
  } catch (err) {
    return risposta({ ok: false, errore: String((err && err.message) || err) });
  }
}

function salva(d) {
  if (!d.cartella || !d.nome) return risposta({ ok: false, errore: 'servono cartella e nome' });
  const cartella = DriveApp.getFolderById(d.cartella);
  const gia = cartella.getFilesByName(d.nome);
  if (gia.hasNext()) return risposta({ ok: true, id: gia.next().getId(), gia: true });
  const blob = Utilities.newBlob(Utilities.base64Decode(d.base64 || ''), d.tipo || 'application/octet-stream', d.nome);
  return risposta({ ok: true, id: cartella.createFile(blob).getId() });
}

function doGet() { return risposta({ ok: true, nome: 'ceraldi-drive', versione: 2 }); }
function risposta(o) { return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON); }

// Da eseguire UNA volta dall'editor (Esegui › autorizza): Google chiede il permesso di usare Drive
function autorizza() { Logger.log(DriveApp.getRootFolder().getName()); }
