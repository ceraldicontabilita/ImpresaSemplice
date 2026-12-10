  // ── Prima nota: registri Cassa, Banca, SumUp come libri con saldo progressivo (21/11/2026, come la vecchia prima nota) e Carte ──
  // Righe dalla più recente, raggruppate per giorno; il saldo si calcola nelle viste prima_nota_cassa_libro / _banca_libro / _sumup_libro (migrazione 0557).
  const NOTA_REGISTRO = {
    cassa: "Cassa: corrispettivi in contanti (entrate), pagamenti in contanti dichiarati e versamenti in banca (uscite). Saldo per esercizio = riporto verificato più le righe. Senza riporto o con incassi contanti da riscontrare, il saldo non è definitivo. Tocca una riga per il dettaglio.",
    banca: "Conto Banco BPM 5462: tutti i movimenti dell'estratto conto, con fornitore e fattura quando sono collegati. Il saldo progressivo comprende anche le liste movimenti provvisorie acquisite. Le vendite dei registri POS si consultano per circuito.",
    sumup: "Conto SumUp: versamenti SumUp, giroconti verso la banca e bonifici a dipendenti e fornitori da estratto.",
    carta: "Pagamenti con carta (Nexi/BNL), dichiarati dal titolare. L'addebito in banca non si conta una seconda volta.",
    provvisori: "Fatture senza prova di pagamento: non entrano in nessun saldo. Il metodo è quello scritto nell'anagrafica del fornitore, mai quello dell'XML. Tocca una riga per decidere.",
  };
  const LIBRI_PN = { cassa: "prima_nota_cassa_libro", banca: "prima_nota_banca_libro", sumup: "prima_nota_sumup_libro" };
  const PRIMO_MESE_PN = { cassa: "2026-01", banca: "2026-01", sumup: "2026-08" };
  const ESITO_PN = { riconciliato: ["Riconciliato", ""], dichiarato: ["Dichiarato", ""], da_verificare: ["Da verificare", "giallo"] };
  let primaNota = [], primaNotaScarti = [], pnRegPrec = null, pnSequenza = 0;
  async function caricaPrimaNota() {
    avviso("");
    const [pn, sc] = await Promise.all([
      tutteLePagine(() => db.from("prima_nota").select("id,registro,data,importo,esito,nota,riferimento,metodo,fattura:fatture(numero,soggetto:soggetti(denominazione))").is("annullato_il", null).order("data", { ascending: false, nullsFirst: false }).order("id")),
      db.from("prima_nota_scarti").select("motivo,dettaglio,report_id").is("risolto_il", null).order("report_id").limit(1000),
    ]);
    const errore = pn.error || sc.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    primaNota = pn.data || []; primaNotaScarti = sc.data || [];
    const regScelto = ricorda("pn_registro"); if (regScelto) { ricorda("pn_registro", ""); if ([...$("pn-registro").options].some((o) => o.value === regScelto)) { $("pn-registro").value = regScelto; $("pn-mese").value = ""; pnRegPrec = null; } }
    disegnaPrimaNota();
  }
  const segnoEuro = (n) => (Number(n) >= 0 ? "+" : "-") + euro(Math.abs(Number(n)));
  function mesiLibro(reg) {
    const limite = reg === "banca" ? "2026-12" : "9999-12";
    const oggi = oggiRoma(), out = [];
    const ultimo = oggi.slice(0, 7) < limite ? oggi.slice(0, 7) : limite;
    let a = Number(ultimo.slice(0, 4)), m = Number(ultimo.slice(5, 7));
    for (let i = 0; i < 400; i++) { const k = a + "-" + String(m).padStart(2, "0"); out.push(k); if (k <= PRIMO_MESE_PN[reg]) break; m--; if (m === 0) { m = 12; a--; } }
    return out;
  }
  function scartiPrimaNota() {
    const sc = $("lista-pn-scarti"); sc.replaceChildren();
    const gruppi = {};
    primaNotaScarti.forEach((x) => { (gruppi[x.motivo] = gruppi[x.motivo] || []).push(x.dettaglio); });
    Object.entries(gruppi).forEach(([motivo, lista]) => {
      const d = el("details", {});
      d.append(el("summary", {}, motivo + " (" + lista.length + ")"), el("p", { class: "muted", style: "overflow-wrap:anywhere" }, lista.join(" · ")));
      sc.append(d);
    });
    if (!primaNotaScarti.length) sc.append(el("p", { class: "muted" }, "Nessuna riga in attesa."));
  }

  // Gli incassi operativi riconciliano prove esistenti; non generano una seconda vendita.
  NOTA_REGISTRO.incassi = "Menu: pagamento dichiarato dall’operatore. B&B: anticipo effettivamente catturato, non ricavo da consumo. Collega ogni quota alla chiusura RT o all’accredito già presente: nessun movimento viene sommato due volte.";
  $("pn-registro").append(el("option", {value:"incassi"}, "Incassi operativi · Menu e B&B"));
  async function disegnaIncassiOperativi() {
    const box=$("lista-pn");box.textContent="Carico gli incassi…";
    const r=await tutteLePagine(()=>db.from("incassi_operativi").select("*").order("data",{ascending:false,nullsFirst:true}).order("chiave"));
    if($("pn-registro").value!=="incassi")return;
    if(r.error){box.textContent="Lettura non riuscita: "+r.error.message;return;}
    box.replaceChildren();const filtro=el("select",{"aria-label":"Stato degli incassi"},el("option",{value:"aperti"},"Da riscontrare"),el("option",{value:"tutti"},"Tutti gli incassi"));const elenco=el("div",{});box.append(el("div",{class:"row"},filtro),elenco);
    const mostra=()=>{const righe=(r.data||[]).filter(x=>filtro.value==="tutti"||x.stato!=="riscontrato");elenco.replaceChildren();if(!righe.length){elenco.append(el("p",{class:"muted"},"Nessun incasso in questo filtro."));return;}
      elenco.append(tabellaGC([
        {t:"Data incasso",v:x=>x.data?data(x.data):"Da verificare"},{t:"Origine",v:x=>x.descrizione},{t:"Metodo",v:x=>x.metodo},
        {t:"Incasso",n:true,v:x=>cassaEuro(x.importo)},{t:"Da riscontrare",n:true,v:x=>cassaEuro(x.da_riscontrare)},
        {t:"Contabilità",v:x=>etichettaGC(x.stato==="riscontrato"?"Riscontrato":x.stato==="parziale"?"Parziale":"Da riscontrare",x.stato==="riscontrato"?"fatto":"giallo")},
        {t:"Prove",az:true,v:x=>pulsanteGC("Collega / rettifica",()=>apriIncassoOrigine(x.ordine_id,x.ricarica_id),"small sec")}
      ],righe));};filtro.addEventListener("change",mostra);mostra();
  }
  async function apriIncassoOrigine(ordine,ricarica) {
    const sopra=el("div",{style:"position:fixed;inset:0;z-index:90;background:#0006;overflow:auto;padding:16px;display:flex;align-items:flex-start;justify-content:center"});
    const box=el("div",{class:"card",style:"background:var(--pannello,#fff);width:min(760px,100%);margin:3vh 0;padding:20px"});
    const corpo=el("div",{}),chiudi=pulsanteGC("Chiudi",()=>sopra.remove(),"small sec");box.append(el("div",{class:"row"},el("h2",{},"Riscontro dell’incasso"),chiudi),corpo);sopra.append(box);document.body.append(sopra);
    const carica=async()=>{
      corpo.textContent="Carico le prove…";
      const campo=ordine!=null?"ordine_id":"ricarica_id",valore=ordine??ricarica;
      const [a,b]=await Promise.all([db.from("incassi_operativi").select("*").eq(campo,valore).limit(1),db.from("incassi_riscontri").select("*").eq(campo,valore).order("id",{ascending:false})]);
      if(a.error||b.error){corpo.textContent="Lettura non riuscita: "+(a.error||b.error).message;return;}
      const x=(a.data||[])[0];corpo.replaceChildren();
      if(!x){corpo.append(el("p",{},"Non c’è un incasso effettivo registrato per questa origine. Gli ordini non pagati e le ricariche in attesa non producono movimenti."));return;}
      corpo.append(el("p",{},x.descrizione+" · "+cassaEuro(x.importo)+" · "+x.metodo+" · "+(x.data?data(x.data):"data da verificare")),el("p",{class:"muted"},"Riscontrato "+cassaEuro(x.riscontrato)+"; da riscontrare "+cassaEuro(x.da_riscontrare)+". Il collegamento usa importi già nei registri e non aggiunge ricavi o denaro."));
      if(ordine!=null){
        const ds=el("details",{});ds.open=!x.data;ds.append(el("summary",{},x.data?"Rettifica la data dell’incasso":"Verifica la data dell’incasso"));
        const dt=el("input",{type:"date",value:x.data||oggiRoma(),max:oggiRoma(),"aria-label":"Data effettiva dell’incasso"});
        const fonte=el("input",{type:"text",placeholder:"Fonte: scontrino / ricevuta / riscontro", "aria-label":"Fonte della data incasso"});
        const stato=el("p",{class:"muted",role:"status"});
        ds.append(el("p",{class:"muted"},"La data in cui premi Pagato non prova quando hai ricevuto il denaro. Indica la data reale verificata. Una rettifica riapre i collegamenti alle prove."),el("div",{class:"row"},dt,fonte,pulsanteGC("Conferma la data",async(b)=>{
          if(!dt.value||fonte.value.trim().length<3){stato.textContent="Indica la data e la fonte del riscontro.";return;}b.disabled=true;
          const r=await db.rpc("incasso_menu_data",{p_ordine:ordine,p_data:dt.value,p_motivo:fonte.value.trim()});b.disabled=false;
          if(r.error){stato.textContent=r.error.message;return;}await carica();if($("pn-registro").value==="incassi")disegnaIncassiOperativi();
        },"small")),stato);corpo.append(ds);
        const storico=await db.from("incassi_date_storico").select("data_precedente,data_verificata,motivo,creato_il").eq("ordine_id",ordine).order("id",{ascending:false});
        if(!storico.error&&(storico.data||[]).length){const h=el("details",{});h.append(el("summary",{},"Storico delle date verificate"));storico.data.forEach(r=>h.append(el("p",{class:"muted"},(r.data_precedente?data(r.data_precedente):"Non indicata")+" → "+data(r.data_verificata)+" · "+r.motivo)));corpo.append(h);}
      }
      if(x.anomalia)corpo.append(el("p",{class:"tag giallo"},x.anomalia));
      if(!x.anomalia&&Number(x.da_riscontrare)>0&&x.data){
        const tipo=el("select",{"aria-label":"Tipo di prova"},el("option",{value:"rt"},"Chiusura RT del giorno"));if(x.metodo!=="contanti")tipo.append(el("option",{value:"banca"},"Accredito bancario"));
        const dal=el("input",{type:"date",value:x.data,"aria-label":"Accrediti dal"}),al=el("input",{type:"date",value:oggiRoma(),"aria-label":"Accrediti al"});
        const scelta=el("select",{"aria-label":"Documento o movimento da collegare",style:"width:100%"});
        const importo=el("input",{type:"text",inputmode:"decimal",value:String(x.da_riscontrare).replace(".",","),"aria-label":"Quota da collegare"});
        const rif=el("input",{type:"text",placeholder:"Numero scontrino / riferimento e riscontro documentale",maxlength:"500","aria-label":"Riferimento documentale"});
        const esito=el("p",{role:"status",class:"muted"});
        let candidati=[];
        const cerca=async()=>{
          scelta.replaceChildren(el("option",{value:""},"Carico…"));esito.textContent="";
          const q=tipo.value==="rt"?db.from("corrispettivi").select("id,data,dispositivo,progressivo,pagato_contanti,pagato_elettronico").eq("data",x.data).order("progressivo")
            :db.from("movimenti_banca").select("id,data_contabile,importo,descrizione").gt("importo",0).gte("data_contabile",dal.value||x.data).lte("data_contabile",al.value||oggiRoma()).order("data_contabile",{ascending:false}).order("id");
          const r=await q.limit(201);if(r.error){esito.textContent=r.error.message;scelta.replaceChildren();return;}candidati=r.data||[];
          scelta.replaceChildren(el("option",{value:""},"Scegli una prova"),...candidati.slice(0,200).map(c=>el("option",{value:String(c.id)},tipo.value==="rt"?data(c.data)+" · RT "+c.dispositivo+" · chiusura "+c.progressivo:"#"+c.id+" · "+data(c.data_contabile)+" · "+cassaEuro(c.importo)+" · "+String(c.descrizione||"").slice(0,80))));
          if(candidati.length>200)esito.textContent="Oltre 200 accrediti: restringi le date per trovare la prova.";else if(!candidati.length)esito.textContent="Nessuna prova nel periodo. Se il contante non è compreso nell’RT, il riscontro resta aperto: non collegarlo a un versamento bancario né creare un secondo incasso.";
        };
        const salva=pulsanteGC("Collega la quota",async(bottone)=>{
          const v=Number(importo.value.replace(",","."));if(!scelta.value||!Number.isFinite(v)||v<=0||v>Number(x.da_riscontrare)||rif.value.trim().length<3){esito.textContent="Scegli una prova, una quota valida e il riferimento documentale.";return;}
          bottone.disabled=true;const r=await db.rpc("incasso_collega",{p_ordine:ordine??null,p_ricarica:ricarica??null,p_corrispettivo:tipo.value==="rt"?scelta.value:null,p_movimento:tipo.value==="banca"?scelta.value:null,p_importo:v,p_riferimento:rif.value.trim()});bottone.disabled=false;
          if(r.error){esito.textContent="Non collegato: "+r.error.message;return;}await carica();if($("pn-registro").value==="incassi")disegnaIncassiOperativi();
        },"small");
        corpo.append(el("div",{class:"row"},tipo,dal,al,pulsanteGC("Cerca prove",cerca,"small sec")),scelta,el("div",{class:"row"},el("label",{},"Quota € ",importo),rif,salva),esito);
        tipo.addEventListener("change",cerca);await cerca();
      }
      if((b.data||[]).length){corpo.append(el("h3",{},"Prove e rettifiche"));(b.data||[]).forEach(r=>{
        const row=el("div",{class:"row"},el("span",{},cassaEuro(r.importo)+" · "+(r.corrispettivo_id?"RT":"Banca #"+r.movimento_id)+" · "+r.riferimento+(r.annullato_il?" · annullato: "+r.annullato_motivo:"")));
        if(!r.annullato_il)row.append(pulsanteGC("Rettifica",async()=>{const motivo=window.prompt("Motivo della rettifica del collegamento (il documento originale resta invariato):");if(!motivo||motivo.trim().length<3)return;const e=await db.rpc("incasso_scollega",{p_id:r.id,p_motivo:motivo.trim()});if(e.error){avviso(e.error.message);return;}await carica();if($("pn-registro").value==="incassi")disegnaIncassiOperativi();},"small sec"));corpo.append(row);
      });}
    };await carica();
  }
