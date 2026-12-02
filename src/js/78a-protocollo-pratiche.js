  // Pratiche e prove: le cifre e gli stati provengono dalle viste operative.
  let paginaPratiche=0, letturaPratiche=0, letturaProve=0, timerPratiche;
  async function caricaPraticheProtocollo(){
    const versione=++letturaPratiche, area=$("pr-area").value, box=$("pr-pratiche-elenco");
    ++letturaProve;$("pr-pratica-dettaglio").replaceChildren();box.textContent="Lettura del registro…";
    let query=db.from("protocollo_pratiche").select("*").eq("area",area);
    if($("pr-solo-verifica").checked)query=query.not("verifica","is",null);
    const cerca=$("pr-pratica-filtro").value.trim();
    if(cerca)query=query.ilike("titolo","%"+cerca.replace(/[\\%_]/g,"\\$&")+"%");
    const dal=paginaPratiche*25;
    const r=await query.order("data_evento",{ascending:false,nullsFirst:false}).order("chiave").range(dal,dal+25);
    if(versione!==letturaPratiche)return;
    if(r.error){box.textContent=r.error.message;return;}
    const righe=r.data||[];box.replaceChildren();
    if(!righe.length)box.append(el("p",{class:"muted"},"Nessuna pratica con questi filtri."));
    for(const x of righe.slice(0,25)){
      const b=pulsanteGC(x.titolo,()=>provePraticaProtocollo(x),"btn small sec");
      box.append(el("div",{class:"row"},b,el("span",{},x.stato||"Stato da verificare"),el("span",{},x.data_evento?data(x.data_evento):"")));
    }
    const nav=el("div",{class:"row"});
    if(paginaPratiche>0)nav.append(pulsanteGC("Precedenti",()=>{paginaPratiche--;caricaPraticheProtocollo();},"btn small sec"));
    if(righe.length>25)nav.append(pulsanteGC("Successive",()=>{paginaPratiche++;caricaPraticheProtocollo();},"btn small sec"));
    box.append(nav);
  }
  async function provePraticaProtocollo(x){
    const turno=++letturaProve, box=$("pr-pratica-dettaglio");
    box.replaceChildren(el("h3",{},x.titolo),protocolloRiga("Stato nel registro",x.stato),protocolloRiga("Fonte",x.fonte||"Da documentare"));
    if(x.importo!=null)box.append(protocolloRiga("Importo",euro(x.importo)));
    if(x.pagato!=null)box.append(protocolloRiga("Pagamento riscontrato",euro(x.pagato)));
    if(x.verifica)box.append(el("p",{class:"msg"},x.verifica));
    box.scrollIntoView({block:"start"});
    const p=await db.rpc("protocollo_prove_pratica",{p_area:x.area,p_chiave:x.chiave});
    if(turno!==letturaProve)return;
    if(p.error){box.append(el("p",{},p.error.message));return;}
    const prove=p.data||[], ids=[...new Set(prove.map(v=>v.documento).filter(Boolean))];
    const copie=new Map(), metadati=new Map();
    for(let i=0;i<ids.length;i+=75){
      const gruppo=ids.slice(i,i+75);
      const [cop,doc]=await Promise.all([
        db.from("documenti_originali_storage").select("documento_id,percorso").in("documento_id",gruppo).eq("stato","verificato"),
        db.from("documenti").select("id,nome_file,sha256").in("id",gruppo)]);
      if(turno!==letturaProve)return;
      if(cop.error||doc.error){box.append(el("p",{},"Lettura dei documenti incompleta."));return;}
      cop.data.forEach(c=>copie.set(c.documento_id,c.percorso));doc.data.forEach(d=>metadati.set(d.id,d));
    }
    if(!prove.length)box.append(el("p",{class:"muted"},"Nessuna prova documentale collegata."));
    for(const v of prove){
      const item=el("div",{class:"row"},el("strong",{},v.etichetta),el("span",{},v.evento||"")), id=v.documento, d=metadati.get(id);
      if(id){
        const percorso=copie.get(id);
        if(percorso)item.append(pulsanteGC("Apri "+v.etichetta.toLocaleLowerCase("it"),()=>apriOriginaleStorage(percorso,d?.nome_file,false),"btn small"));
        item.append(pulsanteGC(percorso?"Scheda documento":"Verifica originale",()=>mostraProtocollo(id),"btn small sec"));
      }
      box.append(item);
    }
    if(x.area!=="posta"&&metadati.size){
      const hashes=[...new Set(Array.from(metadati.values(),d=>d.sha256).filter(Boolean))], messaggi=new Set();
      for(let i=0;i<hashes.length;i+=50){
        const m=await db.from("posta_allegati").select("message_id").in("sha256",hashes.slice(i,i+50)).is("cestinato_il",null);
        if(turno!==letturaProve)return;
        if(m.error){box.append(el("p",{},"Provenienza dalla posta da verificare."));return;}
        m.data.forEach(x=>messaggi.add(x.message_id));
      }
      for(const mid of messaggi)box.append(pulsanteGC("Apri posta di provenienza",async()=>{
        const m=await db.from("protocollo_pratiche").select("*").eq("area","posta").eq("chiave",mid).maybeSingle();
        if(turno!==letturaProve)return;
        if(m.data)provePraticaProtocollo(m.data);else avviso(m.error?.message||"Messaggio da recuperare.");
      },"btn small sec"));
    }
  }
  $("pr-pratiche").addEventListener("toggle",()=>{if($("pr-pratiche").open)caricaPraticheProtocollo();});
  for(const id of ["pr-area","pr-solo-verifica"])$(id).onchange=()=>{paginaPratiche=0;caricaPraticheProtocollo();};
  $("pr-pratica-filtro").oninput=()=>{clearTimeout(timerPratiche);paginaPratiche=0;timerPratiche=setTimeout(caricaPraticheProtocollo,250);};
