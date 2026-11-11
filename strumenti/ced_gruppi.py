import json, collections, re
P=json.load(open('ced_pagine.json'))
ECC={'CRLVCN74L15F839W','CRLVLR88H14F839O'}
lul=[p for p in P if p['tipo'] in('cedolino','presenze') and 'C.U.' not in p['file'] and not re.search(r'/[A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z] - 20\d\d - ', p['file'])]
# gruppi di pagine consecutive con stesso CF e periodo nello stesso file
gruppi=[]
for p in lul:
    k=(p['file'],p['cf'][0],tuple(p['periodo']))
    if gruppi and gruppi[-1]['k']==k and gruppi[-1]['pagine'][-1]==p['pagina']-1:
        gruppi[-1]['pagine'].append(p['pagina']); gruppi[-1]['tipi'].append(p['tipo'])
        if p['netto']: gruppi[-1]['netto']=p['netto']
    else:
        gruppi.append({'k':k,'file':p['file'],'cf':p['cf'][0],'anno':p['periodo'][0],'mese':p['periodo'][1],'pagine':[p['pagina']],'tipi':[p['tipo']],'netto':p['netto']})
def tenere(g): return (g['anno'],g['mese'])>=(2023,1) or (g['cf'] in ECC and (g['anno'],g['mese'])>=(2022,12))
def punteggio(g): return ('cedolino' in g['tipi'], 'LUL Controllo' not in g['file'], len(g['pagine']), g['netto'] is not None)
migliori={}
for g in gruppi:
    if not tenere(g) or 'cedolino' not in g['tipi']: continue
    key=(g['cf'],g['anno'],g['mese'])
    if key not in migliori or punteggio(g)>punteggio(migliori[key]): migliori[key]=g
json.dump([{**g,'k':None} for g in migliori.values()], open('ced_migliori.json','w'))
print('gruppi',len(gruppi),'cedolini tenuti unici',len(migliori), 'pre-periodo', sum(1 for g in gruppi if not tenere(g)))
# nomi
nomi={}
for p in P:
    pass
per_cf=collections.defaultdict(set)
for (cf,a,m) in migliori: per_cf[cf].add((a,m))
print(len(per_cf),'dipendenti')
for cf,s in sorted(per_cf.items()):
    norm=sorted(x for x in s if x[1]<=12)
    first,last=norm[0],norm[-1]
    tutti=[]; a,m=first
    while (a,m)<=last:
        tutti.append((a,m)); m+=1
        if m==13: a,m=a+1,1
    manc=[f'{m:02d}/{a}' for a,m in tutti if (a,m) not in s]
    print(cf, f'{first[1]:02d}/{first[0]}-{last[1]:02d}/{last[0]}', len(norm),'mesi', 'tred:'+','.join(str(a) for a,m in s if m==13), 'MANCANO:', manc)
