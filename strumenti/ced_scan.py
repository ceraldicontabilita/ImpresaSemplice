import subprocess, re, json, sys, os, glob
# Cartella dei PDF dei cedolini: primo argomento, oppure variabile CED_DIR, oppure ./ced
DIR = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('CED_DIR', 'ced')
MESI = {m:i+1 for i,m in enumerate(['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre','tredicesima','quattordicesima'])}
CF = re.compile(r'\b([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])\b')
out = []
for f in sorted(glob.glob(os.path.join(DIR, '**', '*.pdf'), recursive=True)):
    try:
        n = int(re.search(r'Pages:\s+(\d+)', subprocess.run(['pdfinfo', f], capture_output=True, text=True).stdout).group(1))
    except Exception as e:
        out.append({'file': f, 'errore': str(e)}); continue
    txt = subprocess.run(['pdftotext', '-layout', f, '-'], capture_output=True, text=True).stdout
    pages = txt.split('\f')
    for i, t in enumerate(pages[:n]):
        tt = t.replace('s', ' ') if 'PERIODOsDI' in t else t
        cfs = sorted(set(CF.findall(t)))
        per = None
        m = re.search(r'PERIODO\s*(?:s|\s)DI\s*(?:s|\s)(?:RIFERIMENTO|RETRIBUZIONE)[\s\S]{0,4000}?\b(Gennaio|Febbraio|Marzo|Aprile|Maggio|Giugno|Luglio|Agosto|Settembre|Ottobre|Novembre|Dicembre|Tredicesima|Quattordicesima)\b\s*(?:\n\s*)*(20\d\d)', t, re.I)
        if m: per = (int(m.group(2)), MESI[m.group(1).lower()])
        tred = bool(re.search(r'tredicesima|13.\s*mensilit', t, re.I))
        kind = 'cedolino' if re.search(r'NETTO\s*(?:s|\s)DEL\s*(?:s|\s)MESE|TOTALE NETTO', t) else ('presenze' if re.search(r'ORE\s*\n?\s*ORDINARIE|GIORNO', t) else 'altro')
        netto = None
        mm = re.search(r'NETTO\s*(?:s|\s)DEL\s*(?:s|\s)MESE[\s\S]{0,200}?([\d.]+,\d\d)', t)
        if mm: netto = mm.group(1)
        out.append({'file': os.path.relpath(f, DIR), 'pagina': i+1, 'pagine': n, 'cf': cfs, 'periodo': per, 'tipo': kind, 'tred': tred, 'netto': netto, 'inizio': t.strip()[:60]})
json.dump(out, open('ced_pagine.json','w'))
print(len(out))
