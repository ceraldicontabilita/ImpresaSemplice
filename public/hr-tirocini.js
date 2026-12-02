(() => {
  "use strict";
  const $ = id => document.getElementById(id);
  const db = window.supabase.createClient("https://qswbzkfyphpzivjogthe.supabase.co","sb_publishable_8HozqKCYGdsUh2ai1Euk8g_QvlqG2ir");
  const tipi = {
    convenzione:["Convenzione","Controllare l’opzione in premessa, timbro, firma e bollo indicati dal promotore."],
    pfi:["Progetto formativo individuale","Verificare timbro e firma dell’azienda, firma del tutor aziendale e del tirocinante."],
    protocollo:["Protocollo d’intesa","Verificare la vidimazione."],
    privacy_azienda:["Informativa azienda","Registrare la presa visione."],
    privacy_persona:["Informativa tirocinante","Verificare data, opzioni e firma."],
    unilav:["Comunicazione UNILAV","Controllare protocollo, data di invio e decorrenza."],
    pagina:["Pagina mensile del registro","Il fascicolo DADIF prevede 13 copie per le presenze e le firme."],
    registro:["Registro presenze e note","Stampare una copertina e le note di compilazione."],
    dossier:["Dossier individuale","Il tutor aziendale annota attività e valutazione. A conclusione invia al promotore per l’attestazione finale."],
    questionario:["Questionario di gradimento","Da compilare a cura del tirocinante alla conclusione."]
  };
  const letti = new Set();
  let fascicoli = [], persone = new Map(), richiesta = 0;
  const esito = testo => { $("esito").textContent = testo; };
  function nodo(tag,testo) { const e=document.createElement(tag); e.textContent=testo; return e; }
  async function dati(query) { const {data,error}=await query; if(error) throw Error(error.message); return data; }
  function azione(testo,fn) {
    const b=nodo("button",testo); b.type="button"; b.onclick=async()=>{b.disabled=true;try{await fn();}catch(e){esito(e.message);}finally{b.disabled=false;}};return b;
  }
  function scegli(titolo,valori,attuale) {
    const label=nodo("label",titolo), s=document.createElement("select");
    for(const v of valori) s.add(new Option(v,v)); s.value=attuale; label.append(s); return [label,s];
  }
  function mostraAllegato(box,a) {
    const blocco=nodo("article",""); blocco.append(nodo("strong",a.nome),nodo("p",a.stato+" · Firma: "+a.firma));
    if(a.riscontro_originale) blocco.append(nodo("p","Riscontro sull’originale: "+a.riscontro_originale));
    blocco.append(azione("Apri originale",async()=>{
      const file=await dati(db.storage.from(a.bucket).download(a.percorso));
      if(!file.size) throw Error("File vuoto.");
      const u=URL.createObjectURL(file), l=nodo("a","Apri "+a.nome); l.href=u; l.target="_blank"; l.rel="noopener";
      if(!a.nome.toLowerCase().endsWith(".pdf")) l.download=a.nome;
      blocco.append(l); l.click(); letti.add(a.id); setTimeout(()=>{URL.revokeObjectURL(u);l.remove();},120000);
    }));
    if(a.gmail_id){const l=nodo("a","Email di provenienza");l.href="https://mail.google.com/mail/u/?authuser=ceraldigroupsrl%40gmail.com#all/"+encodeURIComponent(a.gmail_id);l.target="_blank";l.rel="noopener";blocco.append(l);}
    const edit=nodo("details",""); edit.append(nodo("summary","Aggiorna verifica"));
    const [lc,c]=scegli("Compilazione",["da verificare","modello vuoto","precompilato","compilato"],a.stato);
    const [lf,f]=scegli("Firma",["da verificare","da firmare","firmato verificato","non richiesta"],a.firma);
    edit.append(lc,lf,azione("Salva verifica",async()=>{
      if(f.value==="firmato verificato" && (!letti.has(a.id)||!confirm("Hai controllato sull’originale tutte le firme richieste?"))) throw Error("Apri l’originale e verifica le firme.");
      await dati(db.from("hr_tirocini_allegati").update({stato:c.value,firma:f.value}).eq("id",a.id).eq("stato",a.stato).eq("firma",a.firma).select("id").single());
      await dettaglio();esito("Verifica registrata.");
    })); blocco.append(edit);box.append(blocco);
  }
  async function dettaglio() {
    const token=++richiesta, id=$("elenco").value, box=$("dettaglio");box.replaceChildren();if(!id)return;
    const pratica=fascicoli.find(x=>x.id===id);
    const allegati=await dati(db.from("hr_tirocini_allegati").select("*").eq("tirocinio_id",id).order("nome"));
    if(token!==richiesta)return;
    const formato=s=>s?s.split("-").reverse().join("/"):"da verificare";
    box.append(nodo("h2",persone.get(pratica.dipendente_id)),nodo("p","Dal "+formato(pratica.inizio)+" al "+formato(pratica.fine)),nodo("p","Promotore: "+(pratica.promotore||"da verificare")+" · Tutor aziendale: "+(pratica.tutor_azienda||"da verificare")+" · Tutor del promotore: "+(pratica.tutor_promotore||"da verificare")));
    if(pratica.fine){const giorni=Math.ceil((Date.parse(pratica.fine+"T23:59:59")-Date.now())/86400000);box.append(nodo("strong",giorni<0?"Tirocinio concluso": "Scadenza tra "+giorni+" giorni"));}
    for(const [tipo,[titolo,istruzioni]] of Object.entries(tipi)){
      const sezione=nodo("section","");sezione.className="scheda";const righe=allegati.filter(a=>a.tipo===tipo);
      sezione.append(nodo("h3",titolo+(righe.length?"":" · Da ricevere")),nodo("p",istruzioni));
      righe.forEach(a=>mostraAllegato(sezione,a));
      const caricamento=nodo("details","");caricamento.append(nodo("summary","Allega una copia"));
      const file=document.createElement("input");file.type="file";file.accept=".pdf,.docx";file.setAttribute("aria-label","File per "+titolo);
      caricamento.append(file,azione("Salva originale",async()=>{
        const f=file.files[0];if(!f||!f.size||f.size>20000000||!(/\.(pdf|docx)$/i).test(f.name))throw Error("Scegli un PDF o DOCX fino a 20 MB.");
        const hash=Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",await f.arrayBuffer())),n=>n.toString(16).padStart(2,"0")).join("");
        const ext=f.name.split(".").pop().toLowerCase(), percorso=hash+"."+ext;
        const {error}=await db.storage.from("hr-tirocini").upload(percorso,f,{upsert:false,contentType:ext==="pdf"?"application/pdf":"application/vnd.openxmlformats-officedocument.wordprocessingml.document"});
        if(error && !(/already exists|duplicate/i).test(error.message))throw error;
        const {error:err}=await db.from("hr_tirocini_allegati").insert({tirocinio_id:id,tipo,nome:f.name,bucket:"hr-tirocini",percorso});
        if(err && err.code!=="23505")throw err;await dettaglio();esito("Originale disponibile.");
      }));sezione.append(caricamento);box.append(sezione);
    }
  }
  async function elenco(id) {
    fascicoli=await dati(db.from("hr_tirocini").select("*").order("inizio",{ascending:false}));
    $("elenco").replaceChildren(...fascicoli.map(x=>new Option(persone.get(x.dipendente_id)+" · "+x.inizio,x.id)));
    if(id)$("elenco").value=id;await dettaglio();
  }
  $("crea").onsubmit=async ev=>{
    ev.preventDefault();const form=ev.currentTarget, b=form.querySelector("button");b.disabled=true;
    try{const fields=Object.fromEntries(new FormData(form));for(const k in fields)fields[k]=fields[k].trim()||null;
      const r=await dati(db.from("hr_tirocini").insert({...fields,dipendente_id:$("persona").value}).select("id").single());
      await elenco(r.id);form.reset();$("nuovo").open=false;esito("Fascicolo creato.");
    }catch(e){esito(e.message);}finally{b.disabled=false;}
  };
  $("elenco").onchange=()=>dettaglio().catch(e=>esito(e.message));
  const accesso=$("accesso-hr");
  accesso.onsubmit=async ev=>{
    ev.preventDefault();
    const bottone=accesso.querySelector("button");
    bottone.disabled=true;
    try{
      const risposta=await db.auth.signInWithPassword({email:$("hr-email").value.trim(),password:$("hr-password").value});
      if(risposta.error)throw Error("Accesso non riuscito. Controlla email e password o apri il recupero dell’accesso.");
      await avvia();
    }catch(e){esito(e.message);}finally{$("hr-password").value="";bottone.disabled=false;}
  };
  async function avvia(){
    accesso.hidden=false;
    $("area").hidden=true;
    if(!(await db.auth.getSession()).data.session){esito("Accedi a ImpresaSemplice con l’account HR autorizzato.");return;}
    if(!await dati(db.rpc("hr_tirocini_ammesso"))){esito("Questo account non è autorizzato ai fascicoli HR.");return;}
    persone=new Map((await dati(db.rpc("hr_tirocini_persone"))).map(x=>[x.id,x.nominativo]));
    $("persona").replaceChildren(new Option("Seleziona la persona",""),...Array.from(persone,([id,n])=>new Option(n,id)));
    await elenco();accesso.hidden=true;$("area").hidden=false;esito("");
  }
  avvia().catch(e=>esito(e.message));
})();