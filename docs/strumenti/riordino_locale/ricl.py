#!/usr/bin/env python3
# Riclassificazione (23/11/2026): di chi è (società o persona), quale conto, tipo e anno, tutto dal testo letto.
# Mai il nome del file. Uscita: ricl.tsv (impronta, percorso_attuale, percorso_nuovo, tipo, titolare, conto, certezza, motivo)
import json, re, collections, sys, os
S = os.path.dirname(os.path.abspath(__file__))
SOC_PIVA = '04523831214'
PERSONE = {  # codice fiscale -> cartella personale (f24_intestatari_personali + cedolini_da_12_2022)
    'CRLVCN74L15F839W': 'Ceraldi Vincenzo', 'CRLVLR88H14F839O': 'Ceraldi Valerio', 'CRLMHL50R01F352F': 'Michele Ceraldi',
    'CRLNNT75M55F352C': 'Ceraldi Antonietta', 'PNAGPP58D48F839K': 'Pane Giuseppina'}
NOMI = [(r'CERALDI\s+VINCENZO|VINCENZO\s+CERALDI', 'Ceraldi Vincenzo'), (r'CERALDI\s+VALERIO|VALERIO\s+CERALDI', 'Ceraldi Valerio'),
        (r'CERALDI\s+MICHELE|MICHELE\s+CERALDI', 'Michele Ceraldi'), (r'CERALDI\s+ANTONIETTA|ANTONIETTA\s+CERALDI', 'Ceraldi Antonietta'),
        (r'PANE\s+GIUSEPPINA|GIUSEPPINA\s+PANE', 'Pane Giuseppina')]
SOC_RE = r'CERALDI\s+GROUP|04523831214'
# conti conosciuti: (abi, numero conto senza zeri) -> (banca, ultime cifre, titolare)
ABI = {'05034': 'Banco BPM', '01005': 'BNL', '03069': 'Intesa Sanpaolo', '02008': 'UniCredit', '03062': 'Mediolanum',
       '36000': 'PayPal', '03015': 'Fineco', '07601': 'Poste', '36772': 'Hype', '03111': 'UBI', '01030': 'MPS', '05387': 'BPER',
       '03440': 'Banco di Desio', '03642': 'Banca Sella', '05142': 'Banca Popolare'}
CONTI = {('05034', '5462'): 'società', ('05034', '5627'): 'società', ('01005', '52380'): 'società', ('01005', '3192'): 'società',
         ('05034', '5459'): 'Ceraldi Vincenzo'}
CARTELLA_CONTO = {('05034', '5462'): 'Banco BPM 5462', ('05034', '5627'): 'Banco BPM 5627', ('01005', '52380'): 'BNL 2380', ('01005', '3192'): 'BNL 3192'}

def conto_letto(t):
    u = t.replace('\n', ' ')
    m = re.search(r'IBAN[^A-Z]{0,80}?I\s?T\s*\d\s?\d\s*[A-Z]\s*(\d{5})\s*(\d{5})\s*([0-9A-Z]{12})', u) or \
        re.search(r'\bI\s?T\s*\d\s?\d\s*[A-Z]\s*(\d{5})\s*(\d{5})\s*(\d{12})\b', u)
    if m: return m.group(1), m.group(3).lstrip('0') or '0', 'IBAN'
    m = re.search(r'Del conto\s+[\d.]+\s+(\d{5})/(\d{12})', u)
    if m: return '05034', m.group(2).lstrip('0'), 'numero conto (filiale %s)' % m.group(1)
    m = re.search(r'Rif\. interni: \d+\.\w+\.\d\d\.\d{4}\.0*(\d{3,6})\b', u)
    if m: return '01005', m.group(1), 'riferimento BNL'
    m = re.search(r'BANCA NAZIONALE DEL LAVORO.{0,200}?Conto:\s*0*(\d+)', u)
    if m: return '01005', m.group(1), 'conto BNL'
    m = re.search(r'SUL CONTO CORRENTE N\.\s*\d{5}\s+0*(\d+)', u)
    if m: return '05034', m.group(1), 'conto della ricevuta'
    m = re.search(r'INDEX:;(\d{5});\d+;\d{5};\d+;(\d{12});', u)
    if m: return m.group(1), m.group(2).lstrip('0'), 'riga INDEX'
    return None

def intestatario(t):
    """chi è il titolare: (nome, prova). Prova forte = blocco «Intestato a/Intestatario/Azienda/Cliente»; debole = solo un nome in testa"""
    u = t.upper()
    for pat in (r'INTESTAT[OA]\s+A\b', r'INTESTATARI[OA]\b', r'RAG\.?\s*SOC\.?/INTESTATARIO', r'^\s*AZIENDA\b', r'INTESTAZIONE\b'):
        m = re.search(pat, u, re.M)
        if not m: continue
        b = u[max(0, m.start() - 160):m.end() + 160]
        s_ = re.search(SOC_RE, b)
        p = sorted(set([n for r, n in NOMI if re.search(r, b)] + [n for cf, n in PERSONE.items() if cf in b]))
        if s_ and not p: return 'società', 'forte'
        if len(p) == 1 and not s_: return p[0], 'forte'
    b = u[:700]
    s_ = re.search(SOC_RE, b)
    p = sorted(set([n for r, n in NOMI if re.search(r, b)] + [n for cf, n in PERSONE.items() if cf in b]))
    if s_ and not p: return 'società', 'debole'
    if len(p) == 1 and not s_: return p[0], 'debole'
    return None, None

def contribuente_f24(t):
    u = t.upper().replace('\n', ' ')
    m = re.search(r'CONTRIBUENTE\s*(?:CODICE FISCALE)?[\s:]*([A-Z0-9]{11,16})', u) or re.search(r'CODICE FISCALE[\s:]*([A-Z]{6}\d\d[A-Z]\d\d[A-Z]\d{3}[A-Z]|\d{11})', u)
    if not m: return None
    cf = m.group(1)
    if cf == SOC_PIVA: return 'società'
    return PERSONE.get(cf, 'altro:' + cf)

def anno_da(t):
    m = re.search(r'\b(\d{1,2})[/.\-](\d{1,2})[/.\-]((?:19|20)\d\d)\b', t)
    if m and 2000 <= int(m.group(3)) <= 2026: return m.group(3)
    m = re.search(r'\b((?:19|20)\d\d)-(\d\d)-(\d\d)\b', t)
    if m and 2000 <= int(m.group(1)) <= 2026: return m.group(1)
    return None

def personale(dest, chi):
    return '95 File personali/' + chi + '/' + dest

def esito(base, tipo, chi, prova, conto, motivo):
    """certo: titolare provato (conto, codice fiscale, blocco intestatario). probabile: solo un nome in testa. incerto: titolare non letto"""
    if chi and chi.startswith('altro:'):
        return base, tipo, None, conto, 'incerto', motivo + ' (%s non conosciuto)' % chi[6:]
    cert = 'certo' if chi and prova == 'forte' else ('probabile' if chi else 'incerto')
    dest = personale(base, chi) if chi and chi != 'società' else base
    return dest, tipo, chi, conto, cert, motivo + (' · titolare: %s (%s)' % (chi, 'provato' if prova == 'forte' else 'solo nome in testa') if chi else ' · titolare non letto')

def classifica(t, e):
    u = t
    # estratti conto di fornitori (non della banca)
    if re.search(r'estratto conto', u[:1500], re.I) and re.search(r'Invio Estratto Conto|risultanze contabili|partite aperte|scadenzario', u[:1500], re.I) and not re.search(r'IBAN|Del conto|\bFATTURA\b', u[:400], re.I):
        return '06 Fornitori/Estratti conto', 'Estratto conto del fornitore', 'società', None, 'certo', 'estratto inviato da un fornitore'
    carta = re.search(r'CARTE DI CREDITO|Carta BNL BUSINESS|ESTRATTO CONTO CARTA|carta di credito n', u[:1500], re.I)
    if carta:
        chi, prova = intestatario(u)
        return esito('03 Banca e pagamenti/Carte di credito', 'Estratto della carta di credito', chi, prova, None, 'carta di credito')
    if re.search(r'Data di riferimento\s+Del conto|ESTRATTO CONTO CORRENTE|ESTRATTO CONTO\b.*\bIBAN|RIEPILOGO CONTO CORRENTE|Estratto conto n\.|ESTRATTO CONTO N\.|Lista Movimenti C/C', u, re.S | re.I):
        tipo = 'Lista movimenti' if re.search(r'Lista Movimenti', u, re.I) else 'Estratto conto'
        c = conto_letto(u)
        if c:
            abi, num, come = c
            banca = ABI.get(abi, 'Banca ' + abi)
            nome_c = CARTELLA_CONTO.get((abi, num), '%s %s' % (banca, num[-4:]))
            base = '03 Banca e pagamenti/' + ('Liste movimenti' if tipo == 'Lista movimenti' else 'Estratti conto/' + nome_c)
            if (abi, num) in CONTI:
                return esito(base, tipo, CONTI[(abi, num)], 'forte', nome_c, 'conto %s letto (%s)' % (nome_c, come))
            chi, prova = intestatario(u)
            return esito(base, tipo, chi, prova, nome_c, 'conto %s letto (%s), non tra i conti conosciuti' % (nome_c, come))
        chi, prova = intestatario(u)
        return '03 Banca e pagamenti/Estratti conto', tipo, chi, None, 'incerto', 'conto non letto nel testo'
    if re.search(r'LIBRO UNICO DEL LAVORO|Codice\s?s?Azienda\s+Ragione\s?s?Sociale|PERIODO\s?s?DI\s?s?RETRIBUZIONE|MESE RETRIBUITO|NETTO DEL MESE|NETTO IN BUSTA|Netto a pagare', u, re.I):
        return '05 Personale/Cedolini paga storici', 'Cedolino o libro unico del lavoro', 'società', None, 'certo', 'cedolino della società (anche quello di un socio dipendente)'
    if re.search(r'MODELLO DI PAGAMENTO UNIFICATO|DELEGA IRREVOCABILE|Mod\. ?F ?24\b', u, re.I):
        a = anno_da(u) or 'senza anno'
        q = bool(re.search(r'QUIETANZA|ESEGUITO|PAGAMENTO EFFETTUATO|ADDEBITATO', u, re.I))
        base = '04 Tributi e contributi/F24/' + ('Quietanze/' if q else 'Modelli/') + a
        chi = contribuente_f24(u)
        if chi: return esito(base, 'F24', chi, 'forte', None, 'contribuente letto')
        chi, prova = intestatario(u)
        return esito(base, 'F24', chi, prova, None, 'contribuente non letto')
    if re.search(r'^DATA \d\d/\d\d/\d{4}\s+RIF\. INTERNO|REGISTRIAMO A VOSTRO (DEBITO|CREDITO)|ricevuta per (ordinante|beneficiario)|DISPOSIZIONE DI BONIFICO|ESITO DISPOSIZIONE', u, re.I | re.M):
        c = conto_letto(u)
        base = '03 Banca e pagamenti/Bonifici e contabili'
        if c and (c[0], c[1]) in CONTI:
            return esito(base, 'Ricevuta di bonifico', CONTI[(c[0], c[1])], 'forte', None, 'conto della ricevuta letto')
        chi, prova = intestatario(u)
        return esito(base, 'Ricevuta di bonifico', chi, prova, None, 'conto della ricevuta non tra quelli conosciuti')
    if re.search(r'Visura (catastale|per immobile|storica)', u, re.I):
        chi, prova = intestatario(u)
        return esito('Visure catastali', 'Visura catastale', chi, prova, None, 'visura')
    if re.search(r'Dettaglio\s+Articolo Prog\. Cartella/Avviso|Cartella di pagamento|AGENZIA DELLE ENTRATE.?RISCOSSIONE', u, re.I):
        base, tp = '04 Tributi e contributi/Riscossione e cartelle/' + (anno_da(u) or 'senza anno'), 'Cartella o atto di riscossione'
    elif re.search(r'sanzione amministrativa|verbale di (accertamento|contestazione)|Codice della Strada', u, re.I):
        base, tp = '04 Tributi e contributi/Verbali e sanzioni', 'Verbale o sanzione'
    elif re.search(r'Ristampa della bolletta|bolletta (luce|gas|acqua)|Servizio Elettrico|fornitura di (gas|energia)', u, re.I):
        base, tp = '07 Società/Utenze', 'Bolletta'
    elif re.search(r'\bFattura\b', u[:600], re.I) and re.search(r'P\.? ?IVA|Partita IVA|ID conto', u, re.I):
        if re.search(r'^Ceraldi Group S\.?r\.?l', u, re.I) and re.search(r'Fattura n', u, re.I) and re.search(r'Spett', u):
            a = anno_da(u)
            if not a:
                m = re.search(r'del \d\d-\w{3}-(\d\d)\b', u)
                a = '20' + m.group(1) if m else None
            return '01 Fatture/Emesse/' + (a or 'senza anno'), 'Fattura emessa (PDF)', 'società', None, 'certo' if a else 'incerto', 'emessa dalla società' + ('' if a else ', anno non letto')
        base, tp = '01 Fatture/Copie di cortesia senza XML', 'Fattura in PDF'
    else:
        return None
    chi, prova = intestatario(u)
    return esito(base, tp, chi, prova, None, tp.lower())

def norm(t):
    return '\n'.join(x.strip() for x in t.split('\n') if x.strip())

def decidi(h, p, t, e):
    """riga del piano: sposta solo se certo; se probabile sposta solo dentro la cartella della stessa persona"""
    x = classifica(norm(t), e)
    if not x: return None
    dest, tipo, chi, conto, cert, motivo = x
    cur = p.rsplit('/', 1)[0] if '/' in p else ''
    nome = p.rsplit('/', 1)[-1]
    if cur == dest: return [h, p, p, tipo, chi or '', conto or '', cert, 'già giusto', motivo]
    stessa = chi and chi != 'società' and cur.startswith('95 File personali/' + chi)
    if cert == 'certo' or (cert == 'probabile' and stessa):
        return [h, p, dest + '/' + nome, tipo, chi or '', conto or '', cert, 'sposta', motivo]
    return [h, p, p, tipo, chi or '', conto or '', cert, 'incerto: resta (proposta: %s)' % dest, motivo]

if __name__ == '__main__':
    T = {}
    for l in open(S + '/T.jsonl'):
        r = json.loads(l); T[r['h']] = r
    G = {}
    for f in ('gest_persone.json', 'gest_95.json'):
        if os.path.exists(S + '/' + f):
            for d in json.load(open(S + '/' + f)): G[d['h']] = d['t']
    out = open(S + '/ricl.tsv', 'w')
    st = collections.Counter()
    for l in open('/mnt/project-files/censimento_locale/indice/indice_file.tsv'):
        a = l.rstrip('\n').split('\t')
        if a[0] == 'impronta_sha256': continue
        h, p, fonte = a[0], a[1], a[3]
        e = p.rsplit('.', 1)[-1].lower() if '.' in p.rsplit('/', 1)[-1] else ''
        if fonte == 'contenuto' and h in T and e in ('pdf', 'p7m', 'eml', 'msg', 'txt', 'docx', 'doc'): t = T[h]['t']
        elif fonte == 'gestionale' and h in G: t = G[h]
        else: continue
        r = decidi(h, p, t, e)
        if not r: continue
        out.write('\t'.join(r + [fonte]) + '\n')
        st[(r[3], r[6], r[7].split(' (')[0])] += 1
    for k, v in sorted(st.items()): print(v, k)
