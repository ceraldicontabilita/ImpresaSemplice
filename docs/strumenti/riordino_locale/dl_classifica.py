#!/usr/bin/env python3
# Rilettura di «00 DA LEGGERE» (23/11/2026): tipo e titolare dal CONTENUTO, mai dal nome. Uscita: piano (sorgente, destinazione, tipo, motivo)
import os, re, sys, json, subprocess, email, email.policy, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ricl import classifica, norm, anno_da
PIVA_SOCIETA = {'04523831214'}
def xml_fattura(t):
    if re.search(r'metadatiFattura|FileMetadati|<[\w:]*(RicevutaConsegna|NotificaScarto|NotificaMancataConsegna|NotificaEsito|RicevutaScarto|AttestazioneTrasmissioneFattura)\b', t):
        return '99 Copie da eliminare/File metadato', 'Metadati o ricevuta SdI della fattura'
    if re.search(r'<[\w:]*DatiCorrispettivi|<[\w:]*Corrispettivi\b|DocumentoCommerciale|<[\w:]*RT\b.*Corrispettiv', t, re.S):
        a = anno_da(t)
        return ('02 Corrispettivi/' + a if a else '90 Da classificare/Corrispettivi non letti'), 'Corrispettivi telematici (XML)'
    if re.search(r'FatturaElettronica', t):
        ced = re.search(r'<[\w:]*CedentePrestatore>.*?<[\w:]*IdCodice>\s*(\w+)', t, re.S)
        paese = re.search(r'<[\w:]*CedentePrestatore>.*?<[\w:]*IdPaese>\s*(\w+)', t, re.S)
        d = re.search(r'<[\w:]*DatiGeneraliDocumento>.*?<[\w:]*Data>\s*((?:19|20)\d\d)-', t, re.S)
        a = d.group(1) if d else None
        if ced and ced.group(1) in PIVA_SOCIETA:
            return ('01 Fatture/Emesse/' + a if a else '90 Da classificare/XML'), 'Fattura elettronica emessa'
        if paese and paese.group(1) != 'IT':
            return '01 Fatture/Estere/' + (a or 'senza anno'), 'Fattura elettronica estera'
        if ced or a:
            return ('01 Fatture/Ricevute/' + a if a else '90 Da classificare/XML'), 'Fattura elettronica ricevuta'
        return '90 Da classificare/XML', 'Fattura elettronica non completa'
    return None


R = os.path.expanduser('~/mnt/Nuova cartella'); D = '00 DA LEGGERE'
U = [l.rstrip('\n').split('\t') for l in open(R + '/_INDICE_CENSIMENTO/lavoro/dl_unici.tsv')]
M = json.load(open(R + '/_INDICE_CENSIMENTO/lavoro/dl_map.json'))
out = open(os.path.expanduser('~/out/dl_piano.tsv'), 'w'); st = collections.Counter()
def testo_pdf(f):
    try: return subprocess.run(['pdftotext', '-l', '3', f, '-'], capture_output=True, timeout=20).stdout.decode('utf-8', 'replace')
    except Exception: return ''
for h, p in U:
    f = R + '/' + p
    if not os.path.exists(f): st['già spostato'] += 1; continue
    e = p.rsplit('.', 1)[-1].lower()
    b = open(f, 'rb').read(400000)
    dest = tipo = None
    if h in M and M[h][0]:
        dest, tipo = M[h][0], M[h][1] + ' (letto dal gestionale)'
    elif b[:1] == b'\x30' and b'1.2.840.113549.1.7' in b[:200]:
        dest, tipo = '07 Società/PEC e comunicazioni/Buste PEC (firme e certificazioni)', 'firma della busta PEC (PKCS#7, nessun documento dentro)'
    elif b'<postacert' in b[:400]:
        dest, tipo = '07 Società/PEC e comunicazioni/Buste PEC (firme e certificazioni)', 'dati di certificazione della PEC (daticert)'
    elif e == 'xml' or b[:5] == b'<?xml':
        x = xml_fattura(b.decode('utf-8', 'replace'))
        if x: dest, tipo = x
    elif e == 'eml':
        m = email.message_from_bytes(b, policy=email.policy.default)
        dest, tipo = '07 Società/PEC e comunicazioni', 'email: ' + str(m.get('subject', ''))[:80]
    elif e == 'pdf':
        t = testo_pdf(f)
        if len(norm(t)) < 30: dest, tipo = '00 DA LEGGERE/Scansioni senza testo', 'PDF senza testo: da leggere come immagine'
        else:
            x = classifica(norm(t), e)
            if x and x[4] == 'certo': dest, tipo = x[0], x[1] + ' · ' + x[5]
    if not dest: st['resta: tipo non letto (' + e + ')'] += 1; continue
    st[dest.split('/')[0] + ' / ' + tipo.split(' (')[0].split(':')[0][:40]] += 1
    out.write('\t'.join([h, p, dest + '/' + p.rsplit('/', 1)[-1], tipo]) + '\n')
for k, v in sorted(st.items(), key=lambda x: -x[1]): print(v, k)
