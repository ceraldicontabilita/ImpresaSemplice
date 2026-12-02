-- Memorizza le scelte del dizionario anche se la referenza viene ricostruita dagli XML.
create or replace function lotti_interno.salva_decisione_articolo()
returns trigger language plpgsql security definer
set search_path to ''
as $funzione$
begin
  if new.stato='da_associare' then
    update public.lotti_decisioni_import
    set attiva=false
    where soggetto_id=new.soggetto_id and chiave=new.chiave and attiva;
  elsif new.stato='escluso' or (new.stato='associato' and new.nome_nostro_id is not null) then
    insert into public.lotti_decisioni_import(soggetto_id,chiave,descrizione_xml,nome_nostro_id,fonte,registrata_il,attiva)
    values (new.soggetto_id,new.chiave,new.descrizione,new.nome_nostro_id,
            coalesce(new.deciso_da,'Dizionario ImpresaSemplice'),coalesce(new.deciso_il,now()),true)
    on conflict(soggetto_id,chiave) do update
      set descrizione_xml=excluded.descrizione_xml, nome_nostro_id=excluded.nome_nostro_id,
          fonte=excluded.fonte, registrata_il=excluded.registrata_il, attiva=true;
  end if;
  return new;
end
$funzione$;

create or replace trigger lotti_salva_decisione_articolo
after update of stato,nome_nostro_id on public.articoli_fornitore
for each row
when ((old.stato,old.nome_nostro_id) is distinct from (new.stato,new.nome_nostro_id))
execute function lotti_interno.salva_decisione_articolo();

CREATE OR REPLACE FUNCTION lotti_interno.conferma(p_request uuid, p_ricetta uuid, p_quantita numeric, p_unita text, p_destinazione text, p_modalita text, p_data date, p_dosi_misurate numeric, p_scelte jsonb, p_impronta text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare piano jsonb; fatto public.produzioni%rowtype; id_nuovo bigint; codice text; seq integer; x jsonb; m jsonb; chiave uuid; nome_ricetta text; origini_ingredienti jsonb;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if p_request is null or p_destinazione is null or p_destinazione not in ('banco','riserve','standard') then raise exception 'Indica la destinazione e riprova'; end if;
  perform pg_advisory_xact_lock(hashtext(p_request::text));
  select * into fatto from public.produzioni where request_id=p_request;
  if found then
    if (fatto.ricetta_id,fatto.quantita,fatto.unita,fatto.destinazione,fatto.modalita,fatto.data_produzione) is distinct from
      (p_ricetta,p_quantita,p_unita,p_destinazione,p_modalita,p_data) or fatto.web_dati->>'storageEquipment' is distinct from p_scelte->>'__conservazione' then raise exception 'Il comando appartiene a una produzione diversa'; end if;
    return jsonb_build_object('esito','gia_registrata','lotto',fatto.lotto_codice,'id',fatto.id);
  end if;
  perform pg_advisory_xact_lock(hashtext('produzione_'||p_data::text));
  -- Anche i prelievi manuali, gli storni e i client precedenti scrivono su questa tabella.
  lock table public.magazzino_movimenti in share row exclusive mode;
  piano:=public.produzione_piano(p_ricetta,p_quantita,p_unita,p_modalita,p_data,p_dosi_misurate,p_scelte);
  if p_impronta is not null and p_impronta is distinct from piano->>'impronta' then raise exception 'Giacenze, ingredienti o lotti cambiati. Ricalcola e verifica la nuova anteprima'; end if;
  select coalesce(max(substring(lotto_codice from '-([0-9]+)$')::integer),0)+1 into seq from public.produzioni where data_produzione=p_data;
  codice:='P'||to_char(p_data,'YYMMDD')||'-'||lpad(seq::text,greatest(length(seq::text),3),'0');
  select coalesce(web_dati #>> '{ricettario_unico,nome}',nome) into strict nome_ricetta from public.ricette where id=p_ricetta;
  -- Conserva l'identità di ciascun ingrediente per la riga XML effettivamente usata.
  select coalesce(jsonb_object_agg(prelievo->>'riga', jsonb_build_object(
    'id', ingrediente->'nome_nostro_id', 'nome', ingrediente->'nome_nostro'
  )), '{}'::jsonb) into origini_ingredienti
  from jsonb_array_elements(piano->'ingredienti') ingrediente
  cross join lateral jsonb_array_elements(ingrediente->'prelievi') prelievo;

  insert into public.produzioni(request_id,ricetta_id,quantita,unita,dosi,destinazione,modalita,data_produzione,scadenza,scadenza_stato,lotto_codice,operatore,web_dati)
  values(p_request,p_ricetta,p_quantita,p_unita,(piano->>'dosi')::numeric,p_destinazione,p_modalita,p_data,(piano#>>'{scadenza,scadenza}')::date,
    piano#>>'{scadenza,stato}',codice,coalesce(auth.jwt()->>'email','sistema'),
    jsonb_strip_nulls(jsonb_build_object('product',nome_ricetta,'productionUnit',p_unita,'productionQuantity',p_quantita,'storageEquipment',piano->'apparecchio',
      'originiIngredienti',origini_ingredienti))) returning id into id_nuovo;
  for x in select value from jsonb_array_elements(piano->'ingredienti') loop
    chiave:=md5(p_request::text||'/'||(x->>'chiave'))::uuid;
    for m in select value from jsonb_array_elements(x->'prelievi') loop
      insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore,produzione_id)
      values((m->>'riga')::bigint,'scarico',(m->>'quantita')::numeric,m->>'unita',
        case when p_scelte->(x->>'chiave')->>'lotto' is null then 'fifo' else 'manuale' end,
        'Produzione '||codice,chiave,coalesce(auth.jwt()->>'email','sistema'),id_nuovo);
    end loop;
    insert into public.produzioni_ingredienti(produzione_id,testo,nome_nostro_id,richiesto_base,famiglia,esito,scaricato_quantita,scaricato_unita)
    values(id_nuovo,x->>'testo',(x->>'nome_nostro_id')::uuid,(x->>'richiesto_base')::numeric,x->>'famiglia',x->>'esito',
      case when x->>'esito'='scaricato' then
        (select sum((movimento->>'base')::numeric) from jsonb_array_elements(x->'prelievi') movimento)
      end,
      case when x->>'esito'='scaricato' then case x->>'famiglia' when 'massa' then 'g' when 'volume' then 'ml' else 'pz' end end);
  end loop;
  return jsonb_build_object('esito','registrata','id',id_nuovo,'lotto',codice,'scadenza',piano->'scadenza');
end $function$;

create or replace view public.produzioni_origini with (security_invoker=true) as
select m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome as ricetta,
       m.riga_id, f.numero as fattura, f.data as data_fattura,
       coalesce(f.denominazione_fornitore_xml, s.denominazione) as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione,
       public.lotto_fornitore_con_pdf(fr.lotti_xml, fr.descrizione, fr.lotti_pdf) as lotto_fornitore,
       sum(case when m.tipo='storno' then -m.quantita else m.quantita end) as quantita,
       max(m.unita) as unita, f.id as fattura_id,
       coalesce((p.web_dati#>>array['originiIngredienti',m.riga_id::text,'id'])::uuid, storico.nome_nostro_id, a.nome_nostro_id) as nome_nostro_id,
       coalesce(p.web_dati#>>array['originiIngredienti',m.riga_id::text,'nome'], n_storico.nome, n.nome) as nome_nostro
from public.magazzino_movimenti m
join public.produzioni p on p.id=m.produzione_id
join public.ricette r on r.id=p.ricetta_id
join public.fatture_righe fr on fr.id=m.riga_id
join public.fatture f on f.id=fr.fattura_id
join public.soggetti s on s.id=f.soggetto_id
left join lateral (
  -- Le registrazioni con anteprima hanno già la chiave del gruppo nel movimento.
  select i.nome_nostro_id
  from public.produzioni_ingredienti i
  where p.web_dati->'originiIngredienti' is null and i.produzione_id=p.id and i.esito='scaricato'
    and md5(p.request_id::text||'/'||i.nome_nostro_id::text||'/'||i.famiglia||'/scaricato')::uuid=m.chiave
  order by i.id
  limit 1
) storico on true
left join public.nomi_nostri n_storico on n_storico.id=storico.nome_nostro_id
left join public.articoli_fornitore a on a.soggetto_id=f.soggetto_id and a.chiave=public.lotti_chiave(fr.descrizione)
left join public.nomi_nostri n on n.id=a.nome_nostro_id
where m.produzione_id is not null
group by m.produzione_id, p.id, r.nome, m.riga_id, f.id, s.denominazione, fr.descrizione, fr.lotti_xml,
         fr.lotti_pdf, storico.nome_nostro_id, n_storico.nome, a.nome_nostro_id, n.nome;
