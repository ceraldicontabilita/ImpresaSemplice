import re, sys, json
A=re.compile(r'^-?\d+,\d{2}-?$')
def num(t):
    neg=t.startswith('-') or t.endswith('-'); v=float(t.strip('-').replace(',','.')); return -v if neg else v
CODE=re.compile(r'^\d{2}(\.\d{2}){0,4}$')
def entries(line):
    toks=[(m.start(),m.group()) for m in re.finditer(r'\S+',line)]
    ini=[]
    for i,(p,t) in enumerate(toks):
        if CODE.match(t) and i+1<len(toks) and (re.match(r"[A-Za-zÀ-ù'(]", toks[i+1][1]) or A.match(toks[i+1][1])) and (i==0 or A.match(toks[i-1][1])): ini.append(i)
    if not ini or ini[0]!=0: return []
    out=[]
    for k,i in enumerate(ini):
        fine=ini[k+1] if k+1<len(ini) else len(toks)
        seg=toks[i:fine]; nums=[]; j=len(seg)
        while j>1 and A.match(seg[j-1][1]): nums.insert(0,num(seg[j-1][1])); j-=1
        out.append({'pos':seg[0][0],'code':seg[0][1],'desc':' '.join(t for p,t in seg[1:j]),'n':nums})
    return out
def leggi(path):
    txt=open(path).read(); lines=txt.replace('\f','\n').split('\n'); sez=None; rows=[]; tot={}; cuts={}
    for l in lines:
        if 'STATO PATRIMONIALE' in l: sez='patrimoniale'
        if 'CONTO ECONOMICO' in l: sez='economico'
        e=entries(l)
        if len(e)==2 and sez: cuts.setdefault(sez,[]).append(e[1]['pos'])
    cut={k:min(v)-1 for k,v in cuts.items()}
    sez=None
    for idx,l in enumerate(lines):
        if 'STATO PATRIMONIALE' in l: sez='patrimoniale'; continue
        if 'CONTO ECONOMICO' in l: sez='economico'; continue
        for m in re.finditer(r"(Totale Attivit\S+|Totale Passivit\S+|Totale Costi|Totale [Rr]icavi|Utile del periodo|Totale a pareggio)\s+((?:-?\d+,\d{2}-?\s*)+)", l):
            tot.setdefault((sez,m.group(1)),[]).append([num(x) for x in m.group(2).split()])
        if sez is None: continue
        m=re.match(r'^\s*Utile esercizio precedente\s+(-?\d+,\d{2})\s+(-?\d+,\d{2})', l)
        if m: rows.append({'sez':sez,'lato':'dx','code':'99','desc':'Utile esercizio precedente','a':{'nr':num(m.group(1)),'fi':num(m.group(2))}}); continue
        e=entries(l)
        for k,x in enumerate(e):
            lato=('sx' if x['pos']<cut[sez] else 'dx') if len(e)==1 else ('sx' if k==0 else 'dx')
            if x['desc']=='' and idx+1<len(lines):
                nx=lines[idx+1]; d=re.sub(r'-?\d+,\d{2}-?','',nx).strip()
                x['desc']=d
            n=x['n']
            if len(n)==0: continue
            if len(n)==1: a={'nr':n[0],'fi':n[0]}
            elif len(n)==2: a={'nr':n[0],'fi':n[1]}
            else: a={'nr':n[-3],'rt':n[-2],'fi':n[-1]}
            rows.append({'sez':sez,'lato':lato,'code':x['code'],'desc':x['desc'],'a':a})
    return rows,tot,cut
if __name__=='__main__':
    r,t,c=leggi(sys.argv[1]); print(len(r),'voci; cut',c)
    from collections import defaultdict
    s=defaultdict(float)
    for e in r:
        if '.' not in e['code']: s[(e['sez'],e['lato'])]+=e['a'].get('fi',0)
    print({k:round(v,2) for k,v in s.items()})
    print({str(k):v for k,v in t.items()})
