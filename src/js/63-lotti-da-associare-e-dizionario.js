  // ── Lotti: da associare e dizionario ──────────────────────────────────────
  let asFornitori = [], asCoda = [], nomiNostri = [], asImportati = null;
  function modoAssocia(m) {
    $("as-modo").querySelectorAll("button").forEach((b) => {
      const attiva = b.dataset.modo === m;
      b.classList.toggle("on", attiva);
      b.setAttribute("aria-pressed", String(attiva));
    });
    $("as-fornitori").hidden = m !== "fornitori"; $("as-prodotti").hidden = m !== "prodotti"; $("as-proposte").hidden = m !== "proposte"; $("as-schede").hidden = m !== "schede"; $("as-dizionario").hidden = m !== "dizionario";
    if (m !== "prodotti") asImportati = null;
    ricorda("associa_modo", m);
    if (m === "fornitori") caricaFornitoriLotti(); else if (m === "dizionario") caricaDizionario(); else if (m === "proposte") caricaProposte(); else if (m === "schede") caricaSchede(); else caricaCoda();
  }

  let esclusioniImport = [];
  function mostraEsclusioniImport(){
    const cerca=$("as-esclusi-cerca").value.trim().toLocaleLowerCase("it");
    const visibili=esclusioniImport.filter(x=>(x.descrizione_xml+" "+x.fonte).toLocaleLowerCase("it").includes(cerca));
    const box=$("as-esclusi-elenco");box.replaceChildren(el("p",{},visibili.length+" decisioni"));
    box.append(tabellaGC([{t:"Descrizione XML",v:x=>x.descrizione_xml},{t:"Motivo o fonte della decisione",v:x=>x.fonte||"Da documentare"}],visibili));
  }
  $("as-esclusi").addEventListener("toggle",async()=>{
    if(!$("as-esclusi").open)return;
    const r=await tutteLePagine(()=>db.from("lotti_decisioni_import").select("soggetto_id,chiave,descrizione_xml,fonte")
      .eq("attiva",true).is("nome_nostro_id",null).order("descrizione_xml").order("soggetto_id").order("chiave"));
    if(r.error){$("as-esclusi-elenco").textContent=r.error.message;return;}
    esclusioniImport=r.data||[];mostraEsclusioniImport();
  });
  $("as-esclusi-cerca").addEventListener("input",mostraEsclusioniImport);
