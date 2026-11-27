#!/usr/bin/env python3
# Piano di riordino della cartella locale: per ogni file decide la cartella dal CONTENUTO
# (impronta sha256 -> censimento del gestionale; altrimenti testo letto; mai il nome del file).
import json, re, collections, os

S = os.path.dirname(os.path.abspath(__file__))
UP = '/mnt/user-data/uploads/Nuova cartella/_INDICE_CENSIMENTO/lavoro/'
PIVA_SOCIETA = {'04523831214'}

size = {}
for l in open(UP + 'elenco_file.tsv'):
    s, m, p = l.rstrip('\n').split('\t', 2)
    size[p] = (int(s), int(m))
H = {}
for l in open(UP + 'impronte.tsv'):
    if l.startswith('#'): continue
    h, p = l.rstrip('\n').split('\t', 1)
    H[p] = h
M = {}
for l in open(S + '/mappa_gestionale.tsv'):
    a = l.rstrip('\n').split('\t')
    if len(a) >= 4: M[a[0]] = a
NOMI = {}
for l in open('/mnt/project-files/censimento_locale/nomi_gestionale.tsv'):
    a = l.rstrip('\n').split('\t', 1)
    if len(a) == 2 and a[1]: NOMI[a[0]] = a[1]
T = {}
for l in open(S + '/T.jsonl'):
    r = json.loads(l); T[r['h']] = r
C = dict(l.rstrip('\n').split('\t') for l in open(S + '/tc.tsv'))
CART = {}
for l in open(S + '/cartella_tc.tsv'):
    a = l.rstrip('\n').split('\t')
    CART[a[0]] = a[1]

def ext(p):
    n = p.rsplit('/', 1)[-1]
    return n.rsplit('.', 1)[-1].lower() if '.' in n else ''

CODE = {'py', 'pyc', 'pyo', 'pyd', 'js', 'jsx', 'ts', 'tsx', 'mjs', 'cjs', 'css', 'scss', 'less', 'map', 'sql', 'sh', 'bash',
        'toml', 'lock', 'yml', 'yaml', 'gs', 'vue', 'svelte', 'ps1', 'bat', 'cmd', 'pyi', 'so', 'dll', 'whl', 'h', 'c', 'cpp',
        'java', 'go', 'rs', 'rb', 'php', 'ipynb', 'patch', 'diff', 'env', 'gitignore', 'dockerfile', 'cfg', 'conf', 'log',
        'woff', 'woff2', 'ttf', 'eot', 'otf', 'ico', 'pack', 'idx', 'sample', 'node', 'tsbuildinfo', 'gscript', 'md'}
ARCH = {'zip', 'gz', 'tgz', 'tar', 'rar', '7z', 'bz2', 'xz'}
PROG = {'exe', 'msi', 'apk', 'dmg', 'bin', 'iso', 'img'}
IMG = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'tif', 'tiff', 'heic', 'jfif', 'svg', 'psd', 'ai', 'eps', 'cr2', 'raw'}
VID = {'mp4', 'mov', 'avi', 'mkv', 'wmv', 'm4v', '3gp', 'mp3', 'wav', 'm4a', 'ogg', 'opus', 'aac', 'flac', 'amr'}
LINK_DRIVE = {'gsheet', 'gdoc', 'gslides', 'gform', 'gdraw', 'gmap', 'gsite', 'gjam', 'glink'}

# radici di progetti software (riconosciute dal contenuto: file di progetto o .git dentro)
ROOTS = set()
for p in size:
    n = p.rsplit('/', 1)[-1]
    d = p.rsplit('/', 1)[0] if '/' in p else ''
    if n in ('package.json', 'requirements.txt', 'pyproject.toml', 'setup.py', 'render.yaml', 'tsconfig.json', 'vite.config.js', 'manage.py'):
        ROOTS.add(d)
    if '/.git/' in '/' + p:
        ROOTS.add(p.split('/.git/')[0] if '/.git/' in p else '')
ROOTS.discard('')
TOPR = sorted(r for r in ROOTS if not any(r != t and r.startswith(t + '/') for t in ROOTS))
def radice(p):
    for r in TOPR:
        if p == r or p.startswith(r + '/'): return r
    return None

def norm(t):
    return '\n'.join(x.strip() for x in t.split('\n') if x.strip())

def anno_da(t, pat=None):
    m = re.search(r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-]((?:19|20)\d\d)\b', t)
    if m and 2000 <= int(m.group(3)) <= 2026: return m.group(3)
    m = re.search(r'\b((?:19|20)\d\d)-(\d\d)-(\d\d)\b', t)
    if m and 2000 <= int(m.group(1)) <= 2026: return m.group(1)
    return None

MESI = 'gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre'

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

def regole_pdf(t, raw):
    u = t
    # intestatario persona (conti e documenti personali, non della società)
    soc = re.search(r'CERALDI GROUP|CERALDI CAFF', u, re.I)
    if re.search(r'Data di riferimento\s+Del conto|ESTRATTO CONTO CORRENTE|ESTRATTO CONTO\b.*\bIBAN|RIEPILOGO CONTO CORRENTE|Estratto conto n\.', u, re.S | re.I):
        conto = re.search(r'0*(5462|5627|2380|3192)\b', u)
        banca = {'5462': 'Banco BPM 5462', '5627': 'Banco BPM 5627', '2380': 'BNL 2380', '3192': 'BNL 3192'}
        if not soc:
            for nome, cart in (('CERALDI VINCENZO', 'Ceraldi Vincenzo'), ('CERALDI VALERIO', 'Ceraldi Valerio'), ('CERALDI MICHELE', 'Michele Ceraldi')):
                if nome in u.upper(): return '95 File personali/' + cart, 'Estratto conto personale'
        if conto: return '03 Banca e pagamenti/Estratti conto/' + banca[conto.group(1)], 'Estratto conto ' + banca[conto.group(1)]
        return '03 Banca e pagamenti/Estratti conto', 'Estratto conto'
    if re.search(r'LIBRO UNICO DEL LAVORO|Codice\s?s?Azienda\s+Ragione\s?s?Sociale|PERIODO\s?s?DI\s?s?RETRIBUZIONE|MESE RETRIBUITO|NETTO DEL MESE|NETTO IN BUSTA|Netto a pagare', u, re.I):
        return '05 Personale/Cedolini paga storici', 'Cedolino o libro unico del lavoro'
    if re.search(r'MODELLO DI PAGAMENTO UNIFICATO|DELEGA IRREVOCABILE|Mod\. ?F ?24\b', u, re.I) or C.get(raw) == 'F24':
        a = anno_da(u)
        if re.search(r'QUIETANZA|ESEGUITO|PAGAMENTO EFFETTUATO|ADDEBITATO', u, re.I):
            return '04 Tributi e contributi/F24/Quietanze/' + (a or 'senza anno'), 'F24 quietanzato'
        return '04 Tributi e contributi/F24/Modelli/' + (a or 'senza anno'), 'Modello F24'
    if re.search(r'Mod(ello)?\.? ?770|DICHIARAZIONE DEI SOSTITUTI D.IMPOSTA', u, re.I):
        a = anno_da(u)
        return '04 Tributi e contributi/Dichiarazioni/770' + ('/' + a if a else ''), 'Modello 770'
    if re.search(r'^Ceraldi Group S\.?r\.?l', u, re.I) and re.search(r'Fattura n', u, re.I) and re.search(r'Spett', u):
        a = anno_da(u)
        if not a:
            m = re.search(r'del \d\d-\w{3}-(\d\d)\b', u)
            a = '20' + m.group(1) if m else None
        return '01 Fatture/Emesse/' + (a or 'senza anno'), 'Fattura emessa (PDF)'
    if re.search(r'Ristampa della bolletta|bolletta (luce|gas|acqua)|Servizio Elettrico|fornitura di (gas|energia)', u, re.I):
        return '07 Società/Utenze', 'Bolletta'
    if re.search(r'\bFattura\b', u[:600], re.I) and re.search(r'P\.? ?IVA|Partita IVA|ID conto', u, re.I):
        if not soc:
            for nome, cart in (('CERALDI VINCENZO', 'Ceraldi Vincenzo'), ('CERALDI VALERIO', 'Ceraldi Valerio'), ('CERALDI MICHELE', 'Michele Ceraldi')):
                if nome in u.upper(): return '95 File personali/' + cart, 'Fattura personale'
        return '01 Fatture/Copie di cortesia senza XML', 'Fattura in PDF (copia, senza XML)'
    if re.search(r'^DATA \d\d/\d\d/\d{4}\s+RIF\. INTERNO|REGISTRIAMO A VOSTRO DEBITO|ricevuta per ordinante', u, re.I):
        if not soc:
            for nome, cart in (('CERALDI VINCENZO', 'Ceraldi Vincenzo'), ('CERALDI VALERIO', 'Ceraldi Valerio'), ('CERALDI MICHELE', 'Michele Ceraldi')):
                if nome in u.upper(): return '95 File personali/' + cart, 'Bonifico personale'
        return '03 Banca e pagamenti/Bonifici e contabili', 'Ricevuta di bonifico'
    if re.search(r'Visura (catastale|per immobile|storica)', u, re.I):
        return '95 File personali/Michele Ceraldi', 'Visura catastale'
    if re.search(r'Dettaglio\s+Articolo Prog\. Cartella/Avviso|Cartella di pagamento|AGENZIA DELLE ENTRATE.?RISCOSSIONE', u, re.I):
        return '04 Tributi e contributi/Riscossione e cartelle/' + (anno_da(u) or 'senza anno'), 'Cartella o atto di riscossione'
    if re.search(r'Lista DM ?10|DM10', u):
        return '04 Tributi e contributi/INPS/DM10/' + (anno_da(u) or 'senza anno'), 'INPS DM10'
    if re.search(r'sanzione amministrativa|verbale di (accertamento|contestazione)|Codice della Strada', u, re.I):
        return '04 Tributi e contributi/Verbali e sanzioni', 'Verbale o sanzione'
    return None

righe = []
gruppi = collections.defaultdict(list)
for p, h in H.items():
    if h.startswith('ERR'):
        continue
    gruppi[h].append(p)

def officiale(p):
    return bool(re.match(r'^(0\d|9\d) ', p))

def scegli(v, dest):
    # il file che resta: quello già nella cartella giusta, poi quello già in una cartella ufficiale,
    # poi il percorso più corto, poi il più vecchio
    def k(p):
        return (0 if dest and p.startswith(dest + '/') else 1, 0 if officiale(p) else 1, p.count('/'), len(p), size[p][1])
    return sorted(v, key=k)[0]

def tipo_contenuto(h, p):
    e = ext(p)
    n = p.rsplit('/', 1)[-1]
    if n.lower() in ('desktop.ini', 'thumbs.db', '.ds_store') or e in LINK_DRIVE:
        return None, 'file di sistema o collegamento Drive: resta dov\'è', 'sistema'
    if h in M:
        _, cart, tipo, dt = M[h][:4]
        if tipo.startswith('Duplicato scartato'):
            return '99 Copie da eliminare/Stesso documento, file diverso', tipo + ' (letto dal gestionale)', 'gestionale'
        if cart == '99 Copie da eliminare/Scansioni senza testo':
            return '00 DA LEGGERE/Scansioni senza testo', 'Scansione senza testo: da leggere come immagine', 'gestionale'
        if cart:
            return cart, tipo + ' (letto dal gestionale)', 'gestionale'
    r = radice(p)
    if r and e not in ('pdf', 'xml', 'p7m', 'eml', 'msg', 'xlsx', 'xls', 'xlsm', 'docx', 'doc', 'odt', 'ods', 'rtf') and e not in IMG | VID:
        return 'Lavoro sul gestionale/Codice vecchio/' + r, 'Progetto software (resta intero)', 'progetto'
    if e in CODE:
        return 'Lavoro sul gestionale/Codice vecchio/File sparsi', 'File di programma', 'codice'
    if e in ARCH:
        return 'Lavoro sul gestionale/Archivi zip', 'Archivio compresso (contenuto non aperto)', 'archivio'
    if e in PROG:
        return 'Lavoro sul gestionale/Programmi', 'Programma di installazione', 'programma'
    if e in IMG or e in VID:
        return None, 'immagine o video: contenuto da leggere, resta dov\'è', 'da leggere'
    if h in T:
        r_ = T[h]; t = norm(r_['t'])
        if len(t) < 30:
            if e == 'pdf':
                return '00 DA LEGGERE/Scansioni senza testo', 'PDF senza testo: da leggere come immagine', 'da leggere'
            return None, 'senza testo leggibile: resta dov\'è', 'da leggere'
        if e in ('xml', 'p7m') or t.startswith('<?xml') or '<' in t[:5]:
            x = xml_fattura(t)
            if x: return x[0], x[1], 'contenuto'
        documento = e in ('pdf', 'eml', 'msg') or (e == 'p7m' and r_['k'] == 'P7M-PDF')
        if not documento:
            if re.search(r'Lista DM ?10 Trasmessi', t):
                return '04 Tributi e contributi/INPS/DM10/senza anno', 'INPS DM10 (elenco)', 'contenuto'
        else:
            x = regole_pdf(t, h)
            if not x and C.get(h):
                x = (CART.get(h) or '90 Da classificare/PDF', C.get(h) + ' (regole del gestionale)')
            if x:
                dest, tipo = x
                if not dest.startswith('95 ') and not re.search(r'CERALDI GROUP|CERALDI CAFF|04523831214', t, re.I):
                    for nome, cart in (('CERALDI VINCENZO', 'Ceraldi Vincenzo'), ('VINCENZO CERALDI', 'Ceraldi Vincenzo'), ('CERALDI VALERIO', 'Ceraldi Valerio'), ('VALERIO CERALDI', 'Ceraldi Valerio'), ('CERALDI MICHELE', 'Michele Ceraldi'), ('MICHELE CERALDI', 'Michele Ceraldi')):
                        if nome in t.upper():
                            return '95 File personali/' + cart, tipo + ' - intestato a persona, non alla società', 'contenuto'
                return dest, tipo, 'contenuto'
        if e == 'eml' or e == 'msg':
            return '07 Società/PEC e comunicazioni', 'Email', 'contenuto'
        if e in ('html', 'htm'):
            return '90 Da classificare/Pagine web salvate', 'Pagina web salvata', 'contenuto'
        if e == 'pdf':
            return '90 Da classificare/PDF', 'PDF letto ma non riconosciuto', 'contenuto'
        if e in ('xml', 'p7m'):
            return '90 Da classificare/XML', 'XML letto ma non riconosciuto', 'contenuto'
        return '90 Da classificare/Fogli e documenti', 'Foglio o documento letto ma non riconosciuto', 'contenuto'
    return None, 'formato non letto: resta dov\'è', 'da leggere'

piano = []
stat = collections.Counter()
for h, v in gruppi.items():
    dest, tipo, fonte = tipo_contenuto(h, v[0])
    keep = scegli(v, dest)
    sistema = fonte == 'sistema'
    for p in v:
        if p == keep or sistema:
            if dest is None:
                nuovo = p
            elif fonte == 'progetto':
                r = radice(p)
                nuovo = 'Lavoro sul gestionale/Codice vecchio/' + p
            else:
                nuovo = dest + '/' + p.rsplit('/', 1)[-1]
            piano.append((h, p, nuovo, tipo, fonte, 'unico' if len(v) == 1 else 'tenuto'))
        else:
            nuovo = '99 Copie da eliminare/Copie identiche/' + p
            piano.append((h, p, nuovo, tipo, fonte, 'copia di ' + keep))

# nomi unici nella destinazione: se due file diversi finiscono con lo stesso nome, si aggiunge [impronta]
viste = collections.Counter(x[2].lower() for x in piano)
fin = []
for h, p, nuovo, tipo, fonte, stato in piano:
    if viste[nuovo.lower()] > 1 and nuovo != p:
        b, dot, e = nuovo.rpartition('.')
        nuovo = (b + ' [' + h[:6] + '].' + e) if dot and '/' not in e else nuovo + ' [' + h[:6] + ']'
    fin.append((h, p, nuovo, tipo, fonte, stato))
# niente file che finisce dentro la cartella di lavoro dell'indice
fin = [x for x in fin if not x[1].startswith('_INDICE_CENSIMENTO/')]

with open(S + '/piano.tsv', 'w') as f:
    f.write('impronta\tpercorso_attuale\tpercorso_nuovo\ttipo_letto\tfonte\tstato\n')
    for x in fin: f.write('\t'.join(x) + '\n')
mosse = [x for x in fin if x[1] != x[2]]
print('file', len(fin), 'da spostare', len(mosse), 'restano', len(fin) - len(mosse))
c = collections.Counter()
for x in fin:
    if x[5].startswith('copia di'): c['99 Copie da eliminare/Copie identiche'] += 1
    else:
        d = x[2].rsplit('/', 1)[0] if x[2] != x[1] else '(resta dov\'è: ' + x[4] + ')'
        c[d] += 1
with open(S + '/piano_cartelle.tsv', 'w') as f:
    for k, v in sorted(c.items()): f.write(f'{k}\t{v}\n')
print(len(c), 'cartelle')
print(collections.Counter(x[4] for x in fin if not x[5].startswith('copia')))
