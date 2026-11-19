import re, json, sys
AMT = re.compile(r'(?<![\d.,])-?\d[\d.]*,\d{2}-?(?!\d)')
def num(t):
    t=t.strip(); neg=t.startswith('-') or t.endswith('-'); v=float(t.strip('-').replace('.','').replace(',','.')); return -v if neg else v
def parse_seg(seg, base, hdr, lato, sez, prev):
    """seg: testo del blocco (posizioni assolute da base). Ritorna (entry|None, partitario|None, ammontare_orfano)"""
    if not seg.strip(): return None
    toks=[(m.start()+base, m.group()) for m in re.finditer(r'\S+', seg)]
    amts=[(m.start()+base, m.end()+base, m.group()) for m in AMT.finditer(seg)]
    # numeri a destra: colonne
    cols=hdr['cols']
    a={}
    for s,e,t in amts:
        # colonna per bordo destro
        best=min(cols.items(), key=lambda kv: abs(kv[1]-e)); a[best[0]]=num(t)
    first_amt = amts[0][0] if amts else None
    pre=[(p,t) for p,t in toks if first_amt is None or p < first_amt]
    if not pre: return ('solo_importi', a)
    rel=pre[0][0]-base
    code=None; part=None; desc_toks=[]
    i=0
    if re.fullmatch(r'\d{2}(\.\d{2}){0,4}', pre[0][1]) and rel<=9:
        code=pre[0][1]; i=1
    elif re.fullmatch(r'\d{1,4}', pre[0][1]) and 9<rel<30:
        part=pre[0][1]; i=1
    desc=' '.join(t for p,t in pre[i:])
    return ('voce', code, part, desc, a)
def header_info(l, nxt):
    cs=[m.start() for m in re.finditer('Conto', l)]
    if len(cs)<2: return None
    ends=lambda w,s: [m.end() for m in re.finditer(w, s)]
    ret=ends('Rettifiche', l); fin=ends('Saldo finale', l); nr=ends('rettificato', nxt or '')
    h=[]
    for k in range(2):
        cols={}
        if k<len(nr): cols['nr']=nr[k]
        if k<len(ret): cols['rt']=ret[k]
        if k<len(fin): cols['fi']=fin[k]
        h.append({'cols':cols})
    return {'c':cs,'h':h}
def leggi(path):
    pagine=open(path).read().split('\f'); out=[]; part=[]; tot={}; riga=0
    sez=None
    for pi,pg in enumerate(pagine):
        L=pg.split('\n'); hi=None
        for i,l in enumerate(L):
            if 'STATO PATRIMONIALE' in l: sez='patrimoniale'
            if 'CONTO ECONOMICO' in l: sez='economico'
            h=header_info(l, L[i+1] if i+1<len(L) else '') if ('Conto' in l and 'Part.' in l) else None
            if h: hi=(i,h); break
        if not hi: continue
        i0,h=hi; cut=h['c'][1]-6
        prev=[None,None]
        ini=i0+2 if 'rettificato' in L[i0+1] else i0+1
        for l in L[ini:]:
            if re.search(r'Totale|Utile del periodo|SEGUE', l):
                for m in re.finditer(r'(Totale Attivit\S+|Totale Passivit\S+|Totale Costi|Totale Ricavi|Utile del periodo|Totale a pareggio)\s+([-\d.,\s]+)', l):
                    tot.setdefault((sez,m.group(1)),[]).append([num(x) for x in AMT.findall(m.group(2))])
                continue
            segs=[(l[:cut],0,'sx',h['h'][0]),(l[cut:] if len(l)>cut else '',cut,'dx',h['h'][1])]
            riga+=1
            for k,(seg,base,lato,hh) in enumerate(segs):
                r=parse_seg(seg,base,hh,lato,sez,prev[k])
                if r is None: continue
                if r[0]=='solo_importi':
                    if prev[k] is not None and not prev[k]['a']: prev[k]['a']=r[1]
                    continue
                _,code,pt,desc,a=r
                if pt is not None: part.append({'sez':sez,'lato':lato,'part':pt,'desc':desc,'a':a,'sotto':prev[k]['code'] if prev[k] else None}); continue
                if code is None:
                    # continuazione descrizione?
                    continue
                e={'sez':sez,'lato':lato,'riga':riga,'code':code,'desc':desc,'a':a}
                out.append(e); prev[k]=e
    return out, part, tot
if __name__=='__main__':
    o,p,t=leggi(sys.argv[1])
    print(len(o),'conti',len(p),'partitari')
    from collections import defaultdict
    s=defaultdict(float)
    for e in o:
        if '.' not in e['code']: s[(e['sez'],e['lato'])]+=e['a'].get('fi',0)
    print({k:round(v,2) for k,v in s.items()})
    print(json.dumps({str(k):v for k,v in t.items()},ensure_ascii=False)[:700])
