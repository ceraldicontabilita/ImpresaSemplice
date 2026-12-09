(() => {
  const URL_DB = "https://qswbzkfyphpzivjogthe.supabase.co";
  const CHIAVE_PUBBLICA = "sb_publishable_8HozqKCYGdsUh2ai1Euk8g_QvlqG2ir"; // chiave pubblica: da sola non legge nulla
  const $ = (id) => document.getElementById(id);
  const avviso = (testo, ok) => { const a = $("avviso"); a.textContent = testo || ""; a.hidden = !testo; a.className = "msg" + (ok ? " ok" : ""); };
  const euro = (v) => v === null || v === undefined ? "non indicato"
    : !Number.isFinite(Number(v)) || String(v).trim()==="" ? "Da verificare"
    : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €";
  // Un elemento con attributi e, dopo, testo o altri elementi (stringhe e numeri diventano testo; null, undefined e false si saltano).
  const el = (tag, attrs = {}, ...figli) => { const e = document.createElement(tag); Object.entries(attrs).forEach(([k, v]) => e.setAttribute(k, v)); figli.flat(Infinity).forEach((f) => { if (f === undefined || f === null || f === false) return; e.append(f instanceof Node ? f : document.createTextNode(String(f))); }); return e; };

  // ── Stampa diretta sulla Epson TM-T20III di rete (ePOS-Print XML), come nel vecchio gestionale ──
  const EPOS_LARGHEZZA = 576, EPOS_NS = "http://www.epson-pos.com/schemas/2011/03/epos-print";
  const MSG_EPOS = { DeviceNotFound: "risponde ma non trova il dispositivo con questo ID: controlla l'ID dispositivo ePOS nella configurazione web", SchemaError: "non ha accettato il comando", PrintSystemError: "segnala un errore del sistema di stampa: spegnila e riaccendila", EPTR_COVER_OPEN: "ha il coperchio aperto", EPTR_REC_EMPTY: "ha finito la carta", EPTR_CUTTER: "ha la taglierina bloccata", EPTR_MECHANICAL: "ha un errore meccanico", EX_DEVICE_BUSY: "è occupata con un altro lavoro: riprova tra qualche secondo", EX_TIMEOUT: "non ha finito di stampare in tempo: controlla carta e coperchio" };
  function righeCanvas(ctx, testo, maxW) { const out = []; let cur = ""; String(testo || "").split(/\s+/).filter(Boolean).forEach((w) => { const t = cur ? cur + " " + w : w; if (cur && ctx.measureText(t).width > maxW) { out.push(cur); cur = w; } else cur = t; }); if (cur) out.push(cur); return out; }
  function rasterizza(data, w, h, soglia) { const per = Math.ceil(w / 8), out = new Uint8Array(per * h); for (let y = 0; y < h; y++) for (let xx = 0; xx < w; xx++) { const i = (y * w + xx) * 4; const lum = data[i + 3] === 0 ? 255 : 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]; if (lum < (soglia || 160)) out[y * per + (xx >> 3)] |= 0x80 >> (xx & 7); } return out; }
  function eposImmagine(bytes, w, h) { let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return '<image width="' + w + '" height="' + h + '" color="color_1" mode="mono">' + btoa(b) + '</image>';
  }
  function eposDocumentoImmagini(immagini) {
    return '<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><epos-print xmlns="' + EPOS_NS + '">' + immagini.join('') + '<feed line="2"/><cut type="feed"/></epos-print></s:Body></s:Envelope>'; }
  function xmlEpos(bytes, w, h) { return eposDocumentoImmagini([eposImmagine(bytes, w, h)]); }
  async function inviaEpos(ip, devid, xml) {
    if (!ip) throw new Error("Scrivi l'indirizzo IP della stampante.");
    if (!/^[A-Za-z0-9_.-]{1,30}$/.test(devid)) throw new Error("ID dispositivo ePOS non valido: solo lettere, cifre, «_», «.» e «-», al massimo 30 caratteri.");
    const ctrl = new AbortController(); const t = setTimeout(() => ctrl.abort(), 12000); let res;
    try { res = await fetch("https://" + ip + "/cgi-bin/epos/service.cgi?devid=" + encodeURIComponent(devid) + "&timeout=10000", { method: "POST", headers: { "Content-Type": "text/xml; charset=utf-8", SOAPAction: '""' }, body: xml, signal: ctrl.signal, targetAddressSpace: "local" }); }
    catch (e) { throw new Error(e.name === "AbortError" ? "La stampante non risponde (" + ip + "): controlla che sia accesa, nella stessa rete wifi e che l'IP sia giusto." : "Non riesco a parlare con la stampante. Controlla: 1) apri https://" + ip + " in Chrome e accetta il certificato; 2) consenti a Chrome l'accesso alla rete locale (lucchetto accanto all'indirizzo); 3) stampante accesa e IP giusto; 4) ePOS-Print attivo nella configurazione web."); }
    finally { clearTimeout(t); }
    if (!res.ok) throw new Error("La stampante ha risposto con errore " + res.status + ": verifica che ePOS-Print sia attivo nella sua configurazione web.");
    const corpo = await res.text(); if (/success="true"/i.test(corpo)) return true;
    const code = (corpo.match(/code="([^"]*)"/i) || [])[1] || ""; throw new Error("La stampante " + (MSG_EPOS[code] || "ha rifiutato il lavoro" + (code ? " (" + code + ")" : "")) + ".");
  }
  // ── Cassa pasticceria: pulsanti locali e conto non fiscale ──
  let cpConfig, cpRighe = [], cpOccupata = false, cpQuantita = "", cpCategoria = "Tutti";
  const CP_COLORI = ["#267548", "#009b83", "#c96d13", "#13a7bd", "#987638", "#745699"];
  let cpVersione = null;
  const cpDipendente = document.body.hasAttribute('data-cassa-dipendente');
  async function cpListinoDipendente() {
    const risposta = await fetch(URL_DB + '/rest/v1/rpc/cassa_dipendente_leggi', {
      method:'POST', headers:{apikey:CHIAVE_PUBBLICA, 'Content-Type':'application/json'},
      body:JSON.stringify({p_token:location.hash.slice(1)})
    });
    if (!risposta.ok) throw new Error(risposta.status >= 500 ? 'Servizio temporaneamente indisponibile.' : 'Link non valido o revocato.');
    return risposta.json();
  }
  async function cpLeggiStampante() {
    const {data, error} = await db.rpc('cassa_stampante_leggi');
    if (error) throw new Error(error.message);
    return data;
  }
  async function cpDestinazioneStampa() {
    const destinazione = cpDipendente ? await cpListinoDipendente() : (await cpLeggiStampante() || cpConfig);
    if (!destinazione.ip || !destinazione.dispositivo) throw new Error('Stampante non configurata. Apri «Stampante» dal gestionale.');
    cpConfig.ip = destinazione.ip;
    cpConfig.dispositivo = destinazione.dispositivo;
    return destinazione;
  }
  async function cpCondividi() {
    const box = $('cp-config');
    box.hidden = false;
    box.replaceChildren(el('p', {}, 'Preparazione del link…'));
    box.scrollIntoView({block:'nearest'});
    try {
      const {ip, dispositivo} = await cpDestinazioneStampa();
      const {data, error} = await db.rpc('cassa_crea_link', {p_ip:ip, p_dispositivo:dispositivo});
      if (error || !/^[0-9a-f]{64}$/.test(data)) throw new Error('Creazione del link non riuscita.');
      const link = new URL('cassa-dipendente.html', location.href);
      link.hash = data;
      const campo = el('input', {readonly:'', value:link.href, 'aria-label':'Link per il dipendente'});
      const copia = cpBottone('Copia link', async () => {
        try { await navigator.clipboard.writeText(link.href); avviso('Link copiato.', true); }
        catch { campo.select(); avviso('Seleziona Copia per copiare il link.'); }
      });
      box.replaceChildren(el('h3', {}, 'Link per il dipendente'), el('p', {}, 'Chi riceve il link può aprire la cassa e stampare dalla rete del locale.'), campo, copia);
      if (navigator.share) box.append(cpBottone('Condividi…', async () => {
        try { await navigator.share({title:'Cassa pasticceria',url:link.href}); }
        catch (e) { if (e.name !== 'AbortError') avviso('Usa Copia link per condividerlo.'); }
      }));
      box.append(cpBottone('Revoca tutti i link', async () => {
        if (!confirm('Disattivare tutti i link dipendente della cassa?')) return;
        const {error} = await db.rpc('cassa_revoca_link');
        if (error) return avviso('Revoca non riuscita.');
        box.hidden = true;
        avviso('Link dipendente revocati.', true);
      }));
    } catch (e) { box.replaceChildren(el('p', {}, e.message)); }
  }
  async function cpCarica() {
    $('cp-corpo').replaceChildren(el('p', {class:'cp-vuoto'}, 'Caricamento pulsanti…'));
    $('cp-config').hidden = true; cpVersione = null;
    try {
      if (cpDipendente) {
        cpConfig = await cpListinoDipendente();
        cpDisegna();
        return;
      }
      let locale = {};
      try { locale = JSON.parse(localStorage.getItem('cassa_pasticceria_v1') || '{}') || {}; } catch { /* La tastiera resta nel gestionale. */ }
      const [{data, error}, stampante] = await Promise.all([db.rpc('cassa_pasticceria_leggi'), cpLeggiStampante().catch(() => null)]);
      if (error) throw new Error(error.message);
      if (!data || !Array.isArray(data.tasti) || typeof data.versione !== 'string') throw new Error('Configurazione non disponibile.');
      cpConfig = {ip:stampante?.ip || locale.ip || '', dispositivo:stampante?.dispositivo || locale.dispositivo || '', tasti:data.tasti};
      cpVersione = data.versione; cpDisegna();
    } catch (e) {
      $('cp-corpo').replaceChildren(el('p', {class:'cp-vuoto'}, 'Pulsanti non disponibili. ' + e.message), cpBottone('Riprova', cpCarica));
    }
  }
  function cpBottone(t, f, classe = 'sec') {
    const b = el('button',{type:'button',class:classe},t); b.disabled=cpOccupata; b.addEventListener('click',f); return b;
  }
  function cpTotale() { return cpRighe.reduce((s,r)=>s+r.centesimi*r.quantita,0); }
  const cpOrdine = new Intl.Collator('it', {sensitivity:'base', numeric:true});
  function cpChiediImporto(nome, aggiungi) {
    const finestra = el('dialog', {class:'cp-importo', 'aria-label':nome});
    const display = el('output', {'aria-label':'Importo', 'aria-live':'polite'});
    const numeri = el('div', {class:'cp-numeri'});
    let valore = '';
    function centesimi() {
      const [euroInteri, decimali = ''] = valore.split(',');
      return Number(euroInteri) * 100 + Number(decimali.padEnd(2, '0'));
    }
    function digita(tasto) {
      if (tasto === '⌫') valore = valore.slice(0, -1);
      else {
        const prossimo = (valore || (tasto === ',' ? '0' : '')) + tasto;
        if (!/^\d{1,4}(,\d{0,2})?$/.test(prossimo)) return;
        valore = prossimo.replace(/^0(?=\d)/, '');
      }
      display.textContent = (valore || '0') + ' €';
      conferma.disabled = centesimi() <= 0;
    }
    const conferma = cpBottone('Aggiungi al conto', () => {
      const prezzo = centesimi();
      if (prezzo <= 0 || !finestra.open) return;
      finestra.close();
      aggiungi(prezzo);
    });
    for (const tasto of ['7','8','9','4','5','6','1','2','3',',','0','⌫']) {
      numeri.append(cpBottone(tasto, () => digita(tasto), 'cp-numero'));
    }
    finestra.addEventListener('keydown', e => {
      if (/^[0-9.,]$/.test(e.key) || e.key === 'Backspace') {
        e.preventDefault();
        digita(e.key === 'Backspace' ? '⌫' : e.key.replace('.', ','));
      }
    });
    finestra.append(el('h3', {}, nome), display, numeri, conferma, cpBottone('Annulla', () => finestra.close()));
    finestra.addEventListener('close', () => finestra.remove(), {once:true});
    $('cp-corpo').append(finestra);
    digita('⌫');
    finestra.showModal();
  }
  function cpDisegna() {
    const box = $('cp-corpo');
    const posizioneProdotti = box.querySelector('.cp-tastiera')?.scrollTop || 0;
    const posizioneConto = box.querySelector('.cp-righe')?.scrollTop || 0;
    box.replaceChildren();
    const stampa = cpBottone(cpOccupata ? 'Invio in corso…' : 'Stampa', () => cpStampa(), 'cp-stampa');
    stampa.disabled = cpOccupata || !cpRighe.length;
    const comandi = el('div', {class:'cp-barra'}, el('strong', {}, 'CERALDI · Cassa pasticceria'), stampa,
      cpDipendente ? null : cpBottone('Configura pulsanti', cpModifica),
      cpDipendente ? null : cpBottone('Stampante', cpModificaStampante),
      cpBottone('Verifica stampante', () => cpStampa(true)),
      cpDipendente ? null : cpBottone('Condividi cassa', cpCondividi), cpBottone('Nuovo conto', () => {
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
    // Sempre in ordine di prezzo (richiesta del titolare); a parità per nome, l'importo libero in fondo.
    const libero = t => cpOrdine.compare(t.nome.trim(), 'Pasticceria a peso') === 0;
    const ordinati = cpConfig.tasti.map((t, i) => ({t, i})).sort((a, b) =>
      (libero(a.t) - libero(b.t)) || a.t.centesimi - b.t.centesimi || cpOrdine.compare(a.t.nome, b.t.nome));
    ordinati.forEach(({t, i}) => {
      if (cpCategoria !== 'Tutti' && (t.categoria || 'Pasticceria') !== cpCategoria) return;
      const variabile = cpOrdine.compare(t.nome.trim(), 'Pasticceria a peso') === 0;
      const aggiungi = centesimi => {
        const q = Number(cpQuantita || 1);
        if (!Number.isInteger(q) || q < 1 || q > 999) return avviso('Indica una quantità da 1 a 999.');
        const r = cpRighe.find(r => r.indice === i && r.nome === t.nome && r.centesimi === centesimi);
        if (r && r.quantita + q > 999) return avviso('Quantità massima per prodotto: 999.');
        if (r) r.quantita += q; else cpRighe.push({...t, centesimi, indice:i, quantita:q});
        cpQuantita = ''; cpDisegna();
      };
      const b = cpBottone('', () => {
        if (variabile) cpChiediImporto(t.nome, aggiungi);
        else aggiungi(t.centesimi);
      }, 'cp-tasto');
      b.style.setProperty('--cp-colore', CP_COLORI.includes(t.colore) ? t.colore : CP_COLORI[i % CP_COLORI.length]);
      b.append(el('span', {class:'cp-prezzo'}, variabile ? 'Importo libero' : euro(t.centesimi / 100)), el('strong', {}, t.nome)); tastiera.append(b);
    });
    if (cpDipendente && !cpConfig.tasti.length) tastiera.append(el('p', {}, 'Nessun prodotto disponibile.'));
    if (!cpDipendente && !cpConfig.tasti.length) tastiera.append(el('div', {class:'cp-vuoto'}, el('strong', {}, 'La tua tastiera prodotti'), el('p', {}, 'Imposta dicitura, prezzo, reparto e colore per ogni pulsante.'), cpBottone('Aggiungi pulsante', cpModifica)));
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
    conto.append(el('div', {class:'cp-comandi-stampa'}, display), numeri,
      el('p', {class:'cp-stampante'}, cpConfig.ip ? 'Stampante ' + cpConfig.ip + ' · quantità, poi prodotto' : 'Stampante da configurare',
        cpDipendente && cpAndroid() ? [' · ', el('a', {href:CP_APK, download:'CassaCeraldi.apk'}, 'Scarica app di stampa 4.4')] : null));
    layout.append(prodotti, conto); box.append(layout);
    tastiera.scrollTop = posizioneProdotti;
    righe.scrollTop = posizioneConto;
  }
  function cpModificaStampante() {
    const box=$('cp-config');box.replaceChildren();box.hidden=false;
    const form=el('form'),ip=el('input',{value:cpConfig.ip,required:'','aria-label':'Indirizzo stampante'}),dispositivo=el('input',{value:cpConfig.dispositivo,required:'','aria-label':'ID dispositivo ePOS'});
    const salva = el('button', {type:'submit'}, 'Salva stampante');
    form.append(el('h3', {}, 'Stampante della cassa'), el('label', {}, 'Indirizzo stampante', ip),
      el('label', {}, 'ID dispositivo ePOS', dispositivo), salva, cpBottone('Chiudi', () => { box.hidden = true; }));
    form.addEventListener('submit', async e => {
      e.preventDefault();
      const indirizzo = ip.value.trim(), nome = dispositivo.value.trim();
      if (!/^(\d{1,3}\.){3}\d{1,3}$/.test(indirizzo) || indirizzo.split('.').some(n => Number(n) > 255)) return avviso('Inserisci un indirizzo IPv4 valido.');
      if (!/^[A-Za-z0-9_.-]{1,30}$/.test(nome)) return avviso('ID dispositivo ePOS non valido.');
      salva.disabled = ip.disabled = dispositivo.disabled = true;
      try {
        const {data, error} = await db.rpc('cassa_stampante_salva', {p_ip:indirizzo, p_dispositivo:nome});
        if (error || !data?.ip || !data?.dispositivo) throw new Error(error?.message || 'Esito del salvataggio non disponibile.');
        cpConfig.ip = data.ip;
        cpConfig.dispositivo = data.dispositivo;
        box.hidden = true;
        cpDisegna();
        avviso('Stampante aggiornata anche per i link già condivisi.', true);
      } catch (e) { avviso('Stampante non salvata. ' + e.message); }
      finally { salva.disabled = ip.disabled = dispositivo.disabled = false; }
    });
    box.append(form); box.scrollIntoView({block:'nearest'});
  }
  function cpModifica() {
    const box=$('cp-config');box.replaceChildren();box.hidden=false;
    const form=el('form');
    form.append(el('h3',{},'Configura pulsanti'));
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
      e.preventDefault();
      const tasti=[];
      for(const c of campi){const p=c.prezzo.value.trim().replace(',','.');if(!c.nome.value.trim()||!/^\d{1,4}(\.\d{1,2})?$/.test(p)||Number(p)<=0)return avviso('Indica dicitura e prezzo da 0,01 a 9999,99 euro per ogni pulsante.');tasti.push({nome:c.nome.value.trim(),centesimi:Math.round(Number(p)*100),categoria:c.categoria.value.trim()||"Pasticceria",colore:c.colore.value});}
      const controlli = [...form.querySelectorAll('button,input,select')];
      controlli.forEach(c => c.disabled = true);
      try {
        const {data, error} = await db.rpc('cassa_pasticceria_salva', {p_tasti:tasti,p_versione:cpVersione});
        if (error) throw new Error(error.message);
        if (!data || typeof data.versione !== 'string') throw new Error('Esito del salvataggio non disponibile. Riapri la cassa per verificare.');
        cpVersione = data.versione; cpConfig.tasti = tasti;
        box.hidden=true; cpDisegna(); avviso('Pulsanti salvati nel gestionale.',true);
      } catch(e) { avviso('Configurazione non salvata: '+e.message); }
      finally { controlli.forEach(c => c.disabled = false); }
    });box.append(form);box.scrollIntoView({block:'nearest'});
  }
  // Una fascia per blocco mantiene continua la cornice anche sui conti lunghi.
  function cpXmlConto() {
    const larghezza = EPOS_LARGHEZZA;
    const margine = 28;
    const immagini = [];
    function fascia(altezza, disegna, prima = false, ultima = false) {
      const cv = document.createElement('canvas');
      cv.width = larghezza;
      cv.height = altezza;
      const ctx = cv.getContext('2d');
      ctx.fillStyle = '#fff';
      ctx.fillRect(0, 0, larghezza, altezza);
      ctx.fillStyle = '#000';
      ctx.fillRect(6, 0, 3, altezza);
      ctx.fillRect(larghezza - 9, 0, 3, altezza);
      if (prima) ctx.fillRect(6, 0, larghezza - 12, 3);
      if (ultima) ctx.fillRect(6, altezza - 3, larghezza - 12, 3);
      ctx.textBaseline = 'middle';
      ctx.letterSpacing = '1px';
      disegna(ctx);
      const punti = ctx.getImageData(0, 0, larghezza, altezza);
      immagini.push(eposImmagine(rasterizza(punti.data, larghezza, altezza), larghezza, altezza));
    }
    function testo(ctx, valore, y, font, allineamento = 'left') {
      ctx.font = font;
      ctx.textAlign = allineamento;
      const x = allineamento === 'center' ? larghezza / 2 : margine;
      ctx.fillText(valore, x, y, larghezza - 2 * margine);
    }
    fascia(166, ctx => {
      testo(ctx, 'CERALDI', 33, 'bold 42px Arial', 'center');
      testo(ctx, 'Cassa pasticceria', 73, 'bold 30px Arial', 'center');
      testo(ctx, 'CONTO NON FISCALE', 109, '24px Arial', 'center');
      testo(ctx, new Date().toLocaleString('it-IT', {timeZone:'Europe/Rome'}), 140, '22px Arial', 'center');
      ctx.fillRect(margine, 163, larghezza - 2 * margine, 2);
    }, true);
    for (const r of cpRighe) {
      // Le parole lunghe vengono adattate alla larghezza da fillText.
      const misura = document.createElement('canvas').getContext('2d');
      misura.font = 'bold 32px Arial';
      misura.letterSpacing = '1px';
      const righe = righeCanvas(misura, r.nome, larghezza - 2 * margine);
      fascia(56 + righe.length * 38, ctx => {
        righe.forEach((nome, i) => testo(ctx, nome, 29 + i * 38, 'bold 32px Arial'));
        const dettaglio = r.quantita + ' × ' + euro(r.centesimi / 100) + ' = ' + euro(r.quantita * r.centesimi / 100);
        testo(ctx, dettaglio, 29 + righe.length * 38, '28px Arial');
      });
    }
    fascia(112, ctx => {
      ctx.fillRect(margine, 0, larghezza - 2 * margine, 3);
      testo(ctx, 'TOTALE', 28, 'bold 26px Arial', 'center');
      testo(ctx, euro(cpTotale() / 100), 75, 'bold 54px Arial', 'center');
    }, false, true);
    return eposDocumentoImmagini(immagini);
  }
  const CP_APK = 'CassaCeraldi.apk?v=4.4';
  const cpAndroid = () => /Android/i.test(navigator.userAgent);
  // Se Chrome resta sulla pagina, l'app Cassa Ceraldi non è installata (o è la versione vecchia con un'altra firma).
  function cpAppMancante() {
    const box = $('cp-config');
    box.hidden = false;
    box.replaceChildren(el('h3', {}, 'Installa l\'app di stampa'),
      el('p', {}, 'La stampa dal tablet passa dall\'app Cassa Ceraldi 4.4, che parla direttamente con la stampante.'),
      el('ol', {}, el('li', {}, 'Se hai già una versione precedente di «Cassa pasticceria Ceraldi», disinstallala (tieni premuta l\'icona › Disinstalla).'),
        el('li', {}, 'Tocca «Scarica app», apri il file e conferma l\'installazione (consenti a Chrome di installare app se lo chiede).'),
        el('li', {}, 'Torna qui e premi di nuovo Stampa. Se non stampa, nell\'app premi «Cerca stampante».')),
      el('a', {href:CP_APK, class:'cp-stampa', download:'CassaCeraldi.apk', style:'display:inline-block;padding:.7em 1.2em;text-decoration:none;color:#fff'}, 'Scarica app'),
      cpBottone('Chiudi', () => { box.hidden = true; }));
    box.scrollIntoView({block:'nearest'});
  }
  async function cpStampa(prova = false) {
    if (cpOccupata || (!prova && !cpRighe.length)) return;
    cpOccupata = true;
    $('cp-config').hidden = true;
    cpDisegna();
    try {
      const android = cpAndroid();
      if (android && cpDipendente) await cpListinoDipendente();
      const destinazione = android ? null : await cpDestinazioneStampa();
      if (android) {
        const righe = prova ? [{nome:'PROVA STAMPANTE CASSA',centesimi:1,quantita:1}] : cpRighe.map(r => ({nome:r.nome,centesimi:r.centesimi,quantita:r.quantita}));
        const ordine = {token:cpDipendente ? location.hash.slice(1) : '',righe};
        if (!cpDipendente) throw new Error('Per la stampa diretta Android usa il link della cassa condivisa.');
        if (prova) ordine.prova = true;
        const indirizzo = 'ceraldiscassa://print?data=' + encodeURIComponent(JSON.stringify(ordine));
        let uscito = false;
        const segna = () => { if (document.hidden) uscito = true; };
        document.addEventListener('visibilitychange', segna);
        window.addEventListener('blur', () => { uscito = true; }, {once:true});
        window.location.href = indirizzo;
        avviso('Si apre Cassa Ceraldi: invia il conto direttamente alla stampante. Se non si apre, installa Cassa Ceraldi dal pulsante qui sotto.', true);
        setTimeout(() => { document.removeEventListener('visibilitychange', segna); if (!uscito && !document.hidden) cpAppMancante(); }, 2500);
      } else {
        const xml = prova ? eposDocumentoImmagini(['<text>PROVA STAMPANTE CASSA - NON FISCALE&#10;</text>']) : cpXmlConto();
        await inviaEpos(destinazione.ip, destinazione.dispositivo, xml);
        avviso(prova ? 'La stampante ha confermato la prova.' : 'La stampante ha confermato il comando di stampa.', true);
      }
    } catch (e) {
      avviso(e.message + (prova ? '' : ' Il conto è conservato. Prima di riprovare controlla se è già uscito.'));
    } finally {
      cpOccupata = false;
      cpDisegna();
    }
  }

cpCarica();
})();
