-- Abbina solo le referenze ancora in coda e provate da una riga di fattura ricevuta.
do $associazioni$
declare voce record; articolo uuid; canonico uuid;
begin
  for voce in
    select * from jsonb_to_recordset($fonti$[{"piva":"01637290634","descrizione":"ZUCCHERO SEM. ERIDANIA KG.25","numero":"1/13894","data_fattura":"2026-11-24","nome":"Zucchero","nuovo":false,"motivo":"Nome usato nell’elenco del titolare per lo zucchero semolato Eridania Fiorentino."},{"piva":"06119081211","descrizione":"SEMOLA GRANO DURO DIVELLA","numero":"1107","data_fattura":"2026-11-23","nome":"Semola","nuovo":false,"motivo":"Voce Semola usata nell’elenco del titolare per la semola di grano duro Sommella."},{"piva":"04352551214","descrizione":"DALLAGIOVANNA FARINA BRIOCHE ''ICE'' CF 25 KG","numero":"171464","data_fattura":"2026-11-24","nome":"Farina 00","nuovo":false,"motivo":"DALL125 e scheda del molino: https://www.mepaalimentari.com/prodotto/dallagiovanna-farina-brioche-ice/ ; https://megadolciaria.it/wp-content/uploads/2020/06/BRIOCHES-ICE.pdf"},{"piva":"04352551214","descrizione":"ELENKA - ZUPPA INGLESE CF 2,6 LT (CT 6CF)","numero":"171464","data_fattura":"2026-11-24","nome":"Estratto zuppa inglese","nuovo":false,"motivo":"ELEN016; formato 6 × 2,6 documentato dal produttore: https://www.elenka.eu/gelateria/estratto-finissimo-di-zuppa-inglese"},{"piva":"04352551214","descrizione":"FILETTI SCORZONE ARANCIA 6X60 FL*CT 4 KG","numero":"167782","data_fattura":"2026-11-17","nome":"Filetti di scorzone d’arancia","nuovo":false,"motivo":"Referenza CESA151 e conferma del titolare del 26/11/2026 per lo stesso XML."},{"piva":"04352551214","descrizione":"MISTO D'UOVO CF 1 LT (CT 6CF)","numero":"172184","data_fattura":"2026-11-25","nome":"Misto d’uovo","nuovo":true,"motivo":"Referenza AIA006; formato e prodotto in https://www.mepaalimentari.com/ovoprodotti/"},{"piva":"04352551214","descrizione":"RUFFINI AROMA LIQUIDO CANNELLA 500CC (CT 25CF)","numero":"171464","data_fattura":"2026-11-24","nome":"Aroma liquido di cannella","nuovo":true,"motivo":"RUFF035 e catalogo del fornitore: https://www.mepaalimentari.com/aromi-essenze-spezie/page/3/"},{"piva":"04352551214","descrizione":"TUORLO D'UOVO CF 1 LT (CT 6CF)","numero":"171464","data_fattura":"2026-11-24","nome":"Tuorlo","nuovo":false,"motivo":"AIA008; ovoprodotto distinto dal misto e dall’albume nel catalogo https://www.mepaalimentari.com/ovoprodotti/"},{"piva":"01992440618","descrizione":"CEDRO A COPPE CANDITO IN CONFEZIONE DA KG 1","numero":"1/201258","data_fattura":"2026-11-17","nome":"Cedro candito","nuovo":true,"motivo":"SAIMA 1236, descrizione XML specifica."},{"piva":"01992440618","descrizione":"CLEMENTINE PICCOLE CANDITE IN CONFEZIONE DA KG 1","numero":"1/201258","data_fattura":"2026-11-17","nome":"Clementine candite","nuovo":true,"motivo":"SAIMA 1235, descrizione XML specifica."},{"piva":"01992440618","descrizione":"FARINA DI GRANO TENERO TIPO \"00\" \"FROZEN\"","numero":"1/201258","data_fattura":"2026-11-17","nome":"Farina 00","nuovo":false,"motivo":"PASINI 011, tipo 00 esplicitato nella riga XML."},{"piva":"01992440618","descrizione":"FICHI CANDITI PICCOLI IN CONFEZIONE DA KG 1","numero":"1/201258","data_fattura":"2026-11-17","nome":"Fichi canditi","nuovo":true,"motivo":"SAIMA 1234, descrizione XML specifica."},{"piva":"01992440618","descrizione":"LIEVITO DI BIRRA ORO PER PASTICCERIA","numero":"1/201258","data_fattura":"2026-11-17","nome":"Lievito di birra","nuovo":false,"motivo":"HIRONDELLE 002; lievito fresco compresso: https://lesaffre.it/wp-content/uploads/2020/03/LHIRONDELLE-ORO.pdf"},{"piva":"01992440618","descrizione":"ZUCCA TRANCE VERDE CANDITA DA KG 1","numero":"1/201258","data_fattura":"2026-11-17","nome":"Zucca candita","nuovo":true,"motivo":"SAIMA 1562, descrizione XML specifica."}]$fonti$::jsonb)
      as s(piva text,descrizione text,numero text,data_fattura date,nome text,nuovo boolean,motivo text)
  loop
    select a.id into articolo
    from public.articoli_fornitore a
    join public.soggetti s on s.id=a.soggetto_id and s.paese='IT' and s.partita_iva=voce.piva
    join public.lotti_fornitori lf on lf.soggetto_id=a.soggetto_id and lf.stato='merce'
    where a.chiave=public.lotti_chiave(voce.descrizione) and a.stato='da_associare'
      and not exists (
        select 1 from public.lotti_decisioni_import d
        where d.soggetto_id=a.soggetto_id and d.chiave=a.chiave and d.attiva
      )
      and exists (
        select 1 from public.fatture f
        join public.fatture_righe r on r.fattura_id=f.id
        where f.soggetto_id=a.soggetto_id and f.verso='ricevuta' and not coalesce(f.nota_credito,false)
          and f.numero=voce.numero and f.data=voce.data_fattura and f.data>=date '2026-01-01'
          and public.lotti_chiave(r.descrizione)=a.chiave and r.prezzo_totale>0 and r.quantita>0
      )
    for update of a;
    if articolo is null then continue; end if;
    select n.id into canonico from public.nomi_nostri n where lower(btrim(n.nome))=lower(btrim(voce.nome));
    if canonico is null then
      if not voce.nuovo then raise exception 'Nome canonico non trovato (%)',voce.nome; end if;
      insert into public.nomi_nostri(nome,creato_da)
      values (voce.nome,'Verifica fatture XML e dizionario 01/12/2026') returning id into canonico;
    end if;
    update public.articoli_fornitore
    set nome_nostro_id=canonico,stato='associato',deciso_il=now(),
        deciso_da='Fattura XML '||voce.numero||' del '||to_char(voce.data_fattura,'DD/MM/YYYY')||'. '||voce.motivo
    where id=articolo and stato='da_associare';
  end loop;
end
$associazioni$;
