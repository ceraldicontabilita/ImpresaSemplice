import json, re, subprocess, os, sys, unicodedata
# Cartella dei PDF dei cedolini: primo argomento, oppure variabile CED_DIR, oppure ./ced
DIR = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('CED_DIR', 'ced')
M=json.load(open('ced_migliori.json'))
os.makedirs('ced_out', exist_ok=True)
def nome(file, pag, cf):
    t=subprocess.run(['pdftotext','-layout','-f',str(pag),'-l',str(pag),os.path.join(DIR,file),'-'],capture_output=True,text=True).stdout
    for line in t.split('\n'):
        if cf in line:
            m=re.search(r"\d{7}\s+([A-Z][A-Z' ]+?)\s{2,}", line)
            if m: return m.group(1).strip()
    m=re.search(r"\d{6}/\d{7}/\d{10}/\s*\n\s*([A-Z][A-Z' ]+?)\s*\n", t)
    return m.group(1).strip() if m else ''
righe=[]
for g in M:
    p=g['pagine']; n=nome(g['file'], p[-1], g['cf']) or nome(g['file'], p[0], g['cf'])
    out=f"ced_out/{g['anno']}-{g['mese']:02d} - {n or 'SENZA NOME'} - {g['cf']}.pdf"
    subprocess.run(['qpdf','--empty','--pages',os.path.join(DIR,g['file']),','.join(map(str,p)),'--',out],check=True)
    righe.append((g['anno'],g['mese'],g['cf'],n,len(p),g['netto'],g['file']))
open('ced_out_elenco.csv','w').write('anno;mese;codice_fiscale;nome;pagine;netto;file_origine\n'+''.join(';'.join(map(lambda x:'' if x is None else str(x),r))+'\n' for r in sorted(righe)))
print(len(righe), sum(1 for r in righe if not r[3]), 'senza nome', sum(1 for r in righe if not r[5]),'senza netto')
