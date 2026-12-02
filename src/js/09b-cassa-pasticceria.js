  // ── Cassa pasticceria: pulsanti locali e conto non fiscale ──
  let cpConfig, cpRighe = [], cpOccupata = false, cpQuantita = "", cpCategoria = "Tutti";
  const CP_COLORI = ["#267548", "#009b83", "#c96d13", "#13a7bd", "#987638", "#745699"];
  let cpVersione = null;
  async function cpCarica() {
    $('cp-corpo').replaceChildren(el('p', {class:'cp-vuoto'}, 'Caricamento pulsanti…'));
    $('cp-config').hidden = true; cpVersione = null;
    try {
      let locale = {};
      try { locale = JSON.parse(localStorage.getItem('cassa_pasticceria_v1') || '{}') || {}; } catch { /* La tastiera resta nel gestionale. */ }
      const {data, error} = await db.rpc('cassa_pasticceria_leggi');
      if (error) throw new Error(error.message);
      if (!data || !Array.isArray(data.tasti) || typeof data.versione !== 'string') throw new Error('Configurazione non disponibile.');
      cpConfig = {ip:locale.ip || '192.168.1.66', dispositivo:locale.dispositivo || 'local_printer', tasti:data.tasti};
      cpVersione = data.versione; cpDisegna();
    } catch (e) {
      $('cp-corpo').replaceChildren(el('p', {class:'cp-vuoto'}, 'Pulsanti non disponibili. ' + e.message), cpBottone('Riprova', cpCarica));
    }
  }
  function cpBottone(t, f, classe = 'sec') {
    const b = el('button',{type:'button',class:classe},t); b.disabled=cpOccupata; b.addEventListener('click',f); return b;
  }
  function cpTotale() { return cpRighe.reduce((s,r)=>s+r.centesimi*r.quantita,0); }
  function cpDisegna() {
    const box = $('cp-corpo'); box.replaceChildren();
    const comandi = el('div', {class:'cp-barra'}, el('strong', {}, 'CERALDI · Cassa pasticceria'),
      cpBottone('Configura pulsanti', cpModifica), cpBottone('Nuovo conto', () => {
        if (cpRighe.length && !confirm('Svuotare il conto corrente?')) return;
        cpRighe = []; cpQuantita = ''; cpDisegna();
      }));
    box.append(comandi);
    const layout = el('div', {class:'cp-layout'}), prodotti = el('div', {class:'cp-prodotti'}), tastiera = el('div', {class:'cp-tastiera'}), conto = el('div', {class:'cp-conto'});
    const categorie = ['Tutti', ...new Set(cpConfig.tasti.map(t => t.categoria || 'Pasticceria'))];
    if (!categorie.includes(cpCategoria)) cpCategoria = 'Tutti';
    const reparti = el('div', {class:'cp-reparti', 'aria-label':'Reparti'});
    categorie.forEach(c => {
      const b = cpBottone(c, () => { cpCategoria = c; cpDisegna(); }, 'cp-reparto');
      b.setAttribute('aria-pressed', String(cpCategoria === c)); reparti.append(b);
    });
    cpConfig.tasti.forEach((t, i) => {
      if (cpCategoria !== 'Tutti' && (t.categoria || 'Pasticceria') !== cpCategoria) return;
      const b = cpBottone('', () => {
        const q = Number(cpQuantita || 1);
        if (!Number.isInteger(q) || q < 1 || q > 999) return avviso('Indica una quantità da 1 a 999.');
        const r = cpRighe.find(r => r.indice === i && r.nome === t.nome && r.centesimi === t.centesimi);
        if (r && r.quantita + q > 999) return avviso('Quantità massima per prodotto: 999.');
        if (r) r.quantita += q; else cpRighe.push({...t, indice:i, quantita:q});
        cpQuantita = ''; cpDisegna();
      }, 'cp-tasto');
      b.style.setProperty('--cp-colore', CP_COLORI.includes(t.colore) ? t.colore : CP_COLORI[i % CP_COLORI.length]);
      b.append(el('span', {class:'cp-prezzo'}, euro(t.centesimi / 100)), el('strong', {}, t.nome)); tastiera.append(b);
    });
    if (!cpConfig.tasti.length) tastiera.append(el('div', {class:'cp-vuoto'}, el('strong', {}, 'La tua tastiera prodotti'), el('p', {}, 'Imposta dicitura, prezzo, reparto e colore per ogni pulsante.'), cpBottone('Aggiungi pulsante', cpModifica)));
    prodotti.append(reparti, tastiera);
    conto.append(el('div', {class:'cp-conto-titolo'}, 'Conto corrente', el('span', {}, 'NON FISCALE')));
    const righe = el('div', {class:'cp-righe'});
    if (!cpRighe.length) righe.append(el('p', {class:'cp-conto-vuoto'}, 'Tocca un prodotto per aggiungerlo al conto.'));
    cpRighe.forEach((r, i) => {
      const meno = cpBottone('−', () => { if (--r.quantita === 0) cpRighe.splice(i, 1); cpDisegna(); });
      meno.setAttribute('aria-label', 'Diminuisci ' + r.nome);
      const piu = cpBottone('+', () => { if (r.quantita < 999) r.quantita++; cpDisegna(); });
      piu.setAttribute('aria-label', 'Aumenta ' + r.nome);
      righe.append(el('div', {class:'cp-riga'}, el('span', {}, r.nome), el('strong', {}, euro(r.quantita * r.centesimi / 100)),
        el('div', {class:'cp-riga-comandi'}, meno, el('span', {'aria-label':'Quantità'}, r.quantita), piu,
          cpBottone('Rimuovi', () => { cpRighe.splice(i, 1); cpDisegna(); }))));
    });
    conto.append(righe, el('p', {class:'cp-totale','aria-live':'polite'}, el('span', {}, 'Totale'), el('strong', {}, euro(cpTotale() / 100))));
    const display = el('output', {class:'cp-display','aria-live':'polite'}, cpQuantita ? 'Quantità: ' + cpQuantita : 'Quantità: 1');
    const numeri = el('div', {class:'cp-numeri', 'aria-label':'Tastierino quantità'});
    ['7','8','9','4','5','6','1','2','3','C','0','⌫'].forEach(n => {
      const b = cpBottone(n, () => {
        if (n === 'C') cpQuantita = '';
        else if (n === '⌫') cpQuantita = cpQuantita.slice(0, -1);
        else if (cpQuantita.length < 3) cpQuantita += n;
        cpDisegna();
      }, 'cp-numero');
      b.setAttribute('aria-label', n === 'C' ? 'Azzera quantità' : n === '⌫' ? 'Cancella ultima cifra' : 'Cifra ' + n); numeri.append(b);
    });
    const stampa = cpBottone(cpOccupata ? 'Invio in corso…' : 'Stampa', cpStampa, 'cp-stampa'); stampa.disabled = cpOccupata || !cpRighe.length;
    conto.append(el('div', {class:'cp-comandi-stampa'}, display, stampa), numeri,
      el('p', {class:'cp-stampante'}, 'Stampante ' + cpConfig.ip + ' · quantità, poi prodotto'));
    layout.append(prodotti, conto); box.append(layout);
  }
  function cpModifica() {
    const box=$('cp-config');box.replaceChildren();box.hidden=false;
    const form=el('form'),ip=el('input',{value:cpConfig.ip,required:'','aria-label':'Indirizzo stampante'}),dispositivo=el('input',{value:cpConfig.dispositivo,required:'','aria-label':'ID dispositivo ePOS'});
    form.append(el('h3',{},'Configura pulsanti e stampante'),el('p',{class:'muted'},'Pulsanti salvati nel gestionale per tutte le postazioni. Stampante impostata in questo browser. Il conto si svuota con «Nuovo conto» o ricaricando la pagina.'),el('label',{},'Indirizzo stampante',ip),el('label',{},'ID dispositivo ePOS',dispositivo));
    const righe=el('div'),campi=[];
    const aggiungi=(t={nome:'',centesimi:0})=>{
      const row=el('div',{class:'cp-campi'}),nome=el('input',{value:t.nome,placeholder:'Dicitura',maxlength:'60',required:'','aria-label':'Dicitura'}),prezzo=el('input',{value:t.centesimi?(t.centesimi/100).toFixed(2):'',placeholder:'Prezzo €',inputmode:'decimal',required:'','aria-label':'Prezzo'}), categoria=el('input',{value:t.categoria||'Pasticceria',maxlength:'30','aria-label':'Reparto',placeholder:'Reparto'}), colore=el('select',{'aria-label':'Colore'});
      CP_COLORI.forEach((v,i)=>{const o=el('option',{value:v},['Verde','Turchese','Arancio','Azzurro','Ocra','Viola'][i]);colore.append(o);});colore.value=CP_COLORI.includes(t.colore)?t.colore:CP_COLORI[campi.length%CP_COLORI.length];
      const c={row,nome,prezzo,categoria,colore};campi.push(c);
      row.append(nome,prezzo,categoria,colore,cpBottone('Elimina',()=>{campi.splice(campi.indexOf(c),1);row.remove();}));righe.append(row);
    };
    cpConfig.tasti.forEach(aggiungi);
    form.append(righe,cpBottone('Aggiungi pulsante',()=>aggiungi()),el('button',{type:'submit'},'Salva configurazione'),cpBottone('Chiudi',()=>{box.hidden=true;}));
    form.addEventListener('submit',async e=>{
      e.preventDefault();const indirizzo=ip.value.trim();
      if(!/^(\d{1,3}\.){3}\d{1,3}$/.test(indirizzo)||indirizzo.split('.').some(n=>Number(n)>255))return avviso('Inserisci un indirizzo IPv4 valido.');
      if(!/^[A-Za-z0-9_.-]{1,30}$/.test(dispositivo.value.trim()))return avviso('ID dispositivo ePOS non valido.');
      const tasti=[];
      for(const c of campi){const p=c.prezzo.value.trim().replace(',','.');if(!c.nome.value.trim()||!/^\d{1,4}(\.\d{1,2})?$/.test(p)||Number(p)<=0)return avviso('Indica dicitura e prezzo da 0,01 a 9999,99 euro per ogni pulsante.');tasti.push({nome:c.nome.value.trim(),centesimi:Math.round(Number(p)*100),categoria:c.categoria.value.trim()||"Pasticceria",colore:c.colore.value});}
      const config={ip:indirizzo,dispositivo:dispositivo.value.trim(),tasti};
      const controlli = [...form.querySelectorAll('button,input,select')];
      controlli.forEach(c => c.disabled = true);
      try {
        const {data, error} = await db.rpc('cassa_pasticceria_salva', {p_tasti:tasti,p_versione:cpVersione});
        if (error) throw new Error(error.message);
        if (!data || typeof data.versione !== 'string') throw new Error('Esito del salvataggio non disponibile. Riapri la cassa per verificare.');
        cpVersione = data.versione; cpConfig = config;
        let messaggio = 'Pulsanti salvati nel gestionale.';
        try { localStorage.setItem('cassa_pasticceria_v1',JSON.stringify({ip:indirizzo,dispositivo:config.dispositivo})); }
        catch { messaggio += ' Indirizzo stampante valido per questa sessione: il browser non consente di conservarlo.'; }
        box.hidden=true; cpDisegna(); avviso(messaggio,true);
      } catch(e) { avviso('Configurazione non salvata: '+e.message); }
      finally { controlli.forEach(c => c.disabled = false); }
    });box.append(form);box.scrollIntoView({block:'nearest'});
  }
  async function cpStampa() {
    if(cpOccupata||!cpRighe.length)return;cpOccupata=true;$('cp-config').hidden=true;cpDisegna();
    const escapeXml=t=>String(t).replace(/[<>&"']/g,c=>({'<':'&lt;','>':'&gt;','&':'&amp;','"':'&quot;',"'":'&apos;'})[c]);
    const righe=['Ceraldi · Cassa pasticceria','CONTO NON FISCALE',new Date().toLocaleString('it-IT',{timeZone:'Europe/Rome'}),'',...cpRighe.flatMap(r=>[r.nome,r.quantita+' x '+euro(r.centesimi/100)+' = '+euro(r.quantita*r.centesimi/100)]),'','TOTALE '+euro(cpTotale()/100)];
    const xml='<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><epos-print xmlns="'+EPOS_NS+'"><text lang="it">'+escapeXml(righe.join('\n')+'\n')+'</text><feed line="3"/><cut type="feed"/></epos-print></s:Body></s:Envelope>';
    try{await inviaEpos(cpConfig.ip,cpConfig.dispositivo,xml);avviso('La stampante ha confermato il comando di stampa.',true);}catch(e){avviso(e.message+' Il conto è conservato. Prima di riprovare controlla se è già uscito.');}finally{cpOccupata=false;cpDisegna();}
  }
