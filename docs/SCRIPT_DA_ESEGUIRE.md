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

## Script 4: ripristino dal cestino degli elementi da recuperare
**Perché**: i connettori Drive sanno solo spostare nel cestino, non ripristinare. Gli elementi sotto sono ancora nel cestino (verificato il 14/11/2026) e vanno recuperati **prima** di svuotarlo.
**Cosa ripristina** (solo questi id; non tocca altro nel cestino):
- pacchetto paghe: cartelle `Dipendenti_Parte_02/03/04_di_04` e zip `Dipendenti_Parte_01..04_di_04` (7 elementi);
- `CERALDI CPB CON ADEGUAMENTO.pdf` (2 copie);
- `PASSAGGIO_DI_CONSEGNE.md`;
- tutto il cestino con cartella madre `1L43HwvbYUYsUhn2R6HeauFbCqAtfgvtX` (LIPE e `PROVA_irregolarita_lipe.json`; le 41 LIPE del punto 5 dell'analisi stanno in `1Nlg8q17meVR6LpAomOmw5c_Di7TULJR-`, cartella già esistente nel vecchio Drive).
Scope necessario: `https://www.googleapis.com/auth/drive` (scrittura). Esegue solo `trashed=False` e **non sposta nulla**.

```python
# riusa la parte di login dello script 1, con SCOPES = ["https://www.googleapis.com/auth/drive"]
# (cancella token.json se esiste: serve un nuovo consenso)
ID = [
 "1CDc1sHW_BNHedmHtc1U0fHvphEuHsc9n","1eUx_s9f9O_d2UPo5K5AKJyZtb47HerN-","1O_yJX89-FDCIPXSfVhK7KPZdCWQrlljX",
 "1NO9a790JbrIes0BCYI26pHjwuyaV7zGl","1wjtkFPxCIKjHVT13wMH33GGiRgzuBBZF","1vo0hUDt0Gkl9Z4es5rQvexY_5yDQnc-E",
 "1-DJDMM_5VEtCeqNxZojrk5LMux8fJB2Y","1QvIIpHgyWoQVv3PLwstsduW0esvXGmjh","1wuTihGl7YlXS13q1PdOGd6z3HNFI-3Iv",
 "1h8pf_UhLEiFljE54xcPW8NJxrreuqEvL",
 "1dUVucJsvcGy_oSgW7YSkNtlof8bl6Qq1","1Ryn0r5_wGsFkhOoMETIb_elC6msNz2yn",  # 2 ricevute spostate in 03/Bonifici ma ancora nel cestino
 "1F4z8U69Lte0kzyhcZq7wzDsNOIAZ20YY",  # VAODES spostato in 07/Atti societari ma ancora nel cestino
]
for parent in ["1L43HwvbYUYsUhn2R6HeauFbCqAtfgvtX", "1Nlg8q17meVR6LpAomOmw5c_Di7TULJR-"]:
    token = None
    while True:
        r = drive.files().list(q=f"'{parent}' in parents and trashed=true", pageSize=1000,
                               pageToken=token, fields="nextPageToken, files(id,name)",
                               supportsAllDrives=True, includeItemsFromAllDrives=True).execute()
        ID += [f["id"] for f in r["files"]]
        token = r.get("nextPageToken")
        if not token: break
ok = 0
for i in dict.fromkeys(ID):
    try:
        drive.files().update(fileId=i, body={"trashed": False}, supportsAllDrives=True).execute()
        ok += 1
    except Exception as e:
        print("non ripristinato", i, e)
print("ripristinati:", ok)
```
Dopo l'esecuzione mi scrivi il numero di «ripristinati» e controllo io che i file siano tornati.

## Cosa NON serve più
- Lettura dei 36 PDF con testo scarso: fatta da qui.
- Confronto md5 dei PDF: fatto da qui (database).
