# Script da eseguire sul computer (da dare uno alla volta lunedì 16/11/2026)

Regola: li ho scritti io, li esegui tu sul PC e mi mandi il risultato. Ognuno **solo legge** Drive e scrive un file CSV; nessuno sposta o cancella niente. Quello che posso fare da qui con i connettori lo faccio io e non compare in questo elenco.

Preparazione (una volta sola): Python 3, `pip install google-api-python-client google-auth-oauthlib`, un file `credentials.json` OAuth «applicazione desktop» del progetto Google con l'API Drive abilitata, scope sola lettura `https://www.googleapis.com/auth/drive.readonly`.

## Script 1: inventario con md5 del Vecchio Drive e di ImpresaSemplice
**Perché**: il connettore non dà l'md5 e restituisce 5 file per pagina; senza md5 non si trovano i doppioni tra circa 616 `.p7m`, 95 e-mail, fogli Excel e zip.
**Risultato**: `inventario_drive.csv` con id, nome, tipo, md5, dimensione, id cartella, percorso. Me lo mandi e confronto io con il database (per md5), poi sposto io i doppioni in `FILE DA ELIMINARE` del vecchio gestionale.

```python
import csv, os
from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build

SCOPES = ["https://www.googleapis.com/auth/drive.readonly"]
RADICI = {  # id cartella -> etichetta
    "1rRWeRQnrHSiu1hVFtFCF_Jn_hVa1iw1G": "ImpresaSemplice",
    "1dK0IWwaVMFDRLJMG28iIM3weSa8aUucL": "Vecchio Drive - ancora da leggere",
}
creds = None
if os.path.exists("token.json"):
    creds = Credentials.from_authorized_user_file("token.json", SCOPES)
if not creds or not creds.valid:
    if creds and creds.expired and creds.refresh_token:
        creds.refresh(Request())
    else:
        creds = InstalledAppFlow.from_client_secrets_file("credentials.json", SCOPES).run_local_server(port=0)
    open("token.json", "w").write(creds.to_json())
drive = build("drive", "v3", credentials=creds)

def figli(pid):
    token = None
    while True:
        r = drive.files().list(
            q=f"'{pid}' in parents and trashed=false", pageSize=1000, pageToken=token,
            fields="nextPageToken, files(id,name,mimeType,md5Checksum,size)",
            supportsAllDrives=True, includeItemsFromAllDrives=True).execute()
        yield from r["files"]
        token = r.get("nextPageToken")
        if not token:
            break

with open("inventario_drive.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["id", "nome", "mime", "md5", "dimensione", "id_cartella", "percorso"])
    pila = [(rid, et) for rid, et in RADICI.items()]
    while pila:
        pid, perc = pila.pop()
        for x in figli(pid):
            if x["mimeType"] == "application/vnd.google-apps.folder":
                pila.append((x["id"], perc + "/" + x["name"]))
            else:
                w.writerow([x["id"], x["name"], x["mimeType"], x.get("md5Checksum", ""),
                            x.get("size", ""), pid, perc])
print("fatto: inventario_drive.csv")
```
Nota privacy: il CSV contiene nomi di file e cartelle (anche di dipendenti). Mandamelo solo qui; non va pubblicato.

## Script 2: inventario del codice del vecchio gestionale
**Perché**: la lettura di `Lavoro sul gestionale/Codice vecchio` si è fermata a metà (cinque pagine da 200 file non lette).
**Risultato**: `inventario_codice.csv`. È lo stesso script 1 con `RADICI = {"1Va1SyEDs3_fADG3hs0u_cWhlmToRupQW": "Lavoro sul gestionale"}` e il nome del file di uscita cambiato in `inventario_codice.csv`.

## Script 3: OCR dei PDF senza testo (solo se serve)
**Perché**: 1.252 «Scansioni senza testo» in `99 Copie da eliminare` e le scansioni nel Vecchio Drive non hanno testo. Prima di cestinare qualcosa va deciso se ci sono documenti utili.
**Stato**: non scritto. Lo preparo solo se lunedì mi dici di voler leggere quelle scansioni; servirebbe `ocrmypdf` o Tesseract sul PC e l'elenco dei file da scaricare (lo preparo io dal database).

## Cosa NON serve più
- Lettura dei 36 PDF con testo scarso: fatta da qui.
- Confronto md5 dei PDF: fatto da qui (database).
