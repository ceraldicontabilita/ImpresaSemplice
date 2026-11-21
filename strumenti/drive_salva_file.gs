/* CERALDI — salva file su Drive (Google Apps Script)
   Da installare UNA volta nell'account ceraldicontabilita@gmail.com (proprietario delle cartelle di Drive).
   Cosa fa: riceve dal gestionale un file (nome, cartella, contenuto) e lo crea nella cartella indicata, a nome del titolare.
   Serve perché l'account di servizio di Google non può creare file su Drive (403 «Service Accounts do not have storage quota»).
   Lo usano: la posta (funzione posta-leggi) e il PDF mensile PayPal (funzione paypal-estratto-pdf).
   Non legge la posta, non cancella e non sposta nulla. Se nella cartella c'è già un file con lo stesso nome, non ne crea un secondo: restituisce quello.
   La chiave (TOKEN) deve essere uguale a impostazioni.drive_script_token nel gestionale. Nel deposito c'è il segnaposto: la chiave vera si incolla solo nello script su Google. */

const TOKEN = 'INCOLLA_QUI_LA_CHIAVE';

function doPost(e) {
  try {
    const d = JSON.parse(e.postData.contents);
    if (!d.token || d.token !== TOKEN) return risposta({ ok: false, errore: 'non autorizzato' });
    if (!d.cartella || !d.nome) return risposta({ ok: false, errore: 'servono cartella e nome' });
    const cartella = DriveApp.getFolderById(d.cartella);
    const gia = cartella.getFilesByName(d.nome);
    if (gia.hasNext()) return risposta({ ok: true, id: gia.next().getId(), gia: true });
    const blob = Utilities.newBlob(Utilities.base64Decode(d.base64 || ''), d.tipo || 'application/octet-stream', d.nome);
    return risposta({ ok: true, id: cartella.createFile(blob).getId() });
  } catch (err) {
    return risposta({ ok: false, errore: String((err && err.message) || err) });
  }
}

function doGet() { return risposta({ ok: true, nome: 'ceraldi-salva-file' }); }
function risposta(o) { return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON); }

// Da eseguire UNA volta dall'editor (Esegui › autorizza): Google chiede il permesso di usare Drive
function autorizza() { Logger.log(DriveApp.getRootFolder().getName()); }
