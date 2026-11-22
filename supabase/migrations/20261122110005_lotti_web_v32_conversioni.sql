-- Collegamento della V32 alle strutture esistenti. Nessuna fattura viene creata o modificata.
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota)
values ('lotti','riga_id','fatture_righe','id','chiave esterna','Origine certa del carico fisico verificato dalla web app V32') on conflict do nothing;
alter table public.lotti add column if not exists riga_id bigint references public.fatture_righe(id);
alter table public.lotti add column if not exists web_chiave text;
alter table public.lotti add column if not exists web_dati jsonb;
create unique index if not exists lotti_web_chiave_unique on public.lotti(web_chiave) where web_chiave is not null;
alter table public.produzioni add column if not exists web_dati jsonb;
alter table public.ricette add column if not exists web_dati jsonb;

create or replace function public.lotti_web_v32_bootstrap() returns jsonb
language plpgsql security invoker set search_path='' as $$
declare s jsonb;
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 select valore::jsonb into s from public.impostazioni where chiave='lotti_web_v32_interfaccia';
 return jsonb_build_object('snapshot',s,
 'ricette',(select coalesce(jsonb_agg(to_jsonb(r) order by r.id),'[]') from public.ricette r),
 'ingredienti',(select coalesce(jsonb_agg(to_jsonb(i) order by i.ricetta_id,i.ordine,i.id),'[]') from public.ricette_ingredienti i),
 'nomi',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'nome',nome,'illimitato',illimitato)),'[]') from public.nomi_nostri),
 'foto',(select coalesce(jsonb_agg(to_jsonb(i)),'[]') from public.ricette_immagini i where i.url is not null));
end $$;

create or replace function public.lotti_web_v32_fatture(p_dopo bigint default 0,p_limite integer default 200,p_anno integer default extract(year from now())::integer) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare a jsonb;
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 if p_dopo<0 or p_limite not between 1 and 200 or p_anno not between 2019 and extract(year from now())::integer then raise exception 'Paginazione non valida'; end if;
 select coalesce(jsonb_agg(x.dati order by x.id),'[]') into a from (
 select r.id,jsonb_build_object('id',r.id::text,'numero_linea',r.numero_linea,'descrizione',r.descrizione,'quantita',r.quantita,
 'unita_misura',r.unita_misura,'prezzo_unitario',r.prezzo_unitario,'prezzo_totale',r.prezzo_totale,'aliquota_iva',r.aliquota_iva,
 'nome_nostro',nn.nome,
 'fattura',jsonb_build_object('id',f.id,'documento_id',f.documento_id,'soggetto_id',f.soggetto_id,'numero',f.numero,'data',f.data,'tipo_documento',f.tipo_documento,'nota_credito',f.nota_credito,'divisa',f.divisa,'totale',f.totale,'fornitore',s.denominazione,'partita_iva',s.partita_iva,'paese',s.paese,'sha256',d.sha256)) dati
 from public.fatture_righe r join public.fatture f on f.id=r.fattura_id join public.soggetti s on s.id=f.soggetto_id
 join public.documenti d on d.id=f.documento_id
 left join lateral (select min(a.nome_nostro_id::text)::uuid as nome_nostro_id from public.articoli_fornitore a where a.soggetto_id=f.soggetto_id and a.descrizione=r.descrizione and coalesce(a.unita_misura,'')=coalesce(r.unita_misura,'') and a.stato='associato' having count(distinct a.nome_nostro_id)=1) art on true
 left join public.nomi_nostri nn on nn.id=art.nome_nostro_id
 where r.id>p_dopo and f.verso='ricevuta' and f.data>=make_date(p_anno,1,1)
 and exists(select 1 from public.lotti_fornitori lf where lf.soggetto_id=f.soggetto_id and lf.stato='merce')
 and exists(select 1 from public.fornitori_anagrafica fa where fa.soggetto_id=f.soggetto_id and coalesce(fa.escluso_magazzino,false)=false and coalesce(fa.cessato,false)=false)
 order by r.id limit p_limite+1) x;
 return jsonb_build_object('righe',a,'limite',p_limite,'fonte','ImpresaSemplice');
end $$;

create or replace function public.lotti_web_v32_salva(p_versione bigint,p_dati jsonb,p_operatore text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare current_snapshot jsonb; old_state jsonb; old_version bigint; r jsonb; prior jsonb; l jsonb; t jsonb; b jsonb; rr record; physical public.lotti; v_prod bigint; recipe_uuid uuid; old_r jsonb; q numeric; u text; stock text; lottext text; v_ric public.ricette; counter integer:=0; native_q numeric; native_u text; native_factor numeric;
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 if jsonb_typeof(p_dati)<>'object' or jsonb_typeof(p_dati->'recipes')<>'array' or jsonb_typeof(p_dati->'lots')<>'array' or jsonb_typeof(p_dati->'lines')<>'array' or octet_length(p_dati::text)>16000000 then raise exception 'Archivio non valido'; end if;
 perform pg_advisory_xact_lock(hashtext('ceraldi_lotti_web_v32'));
 select valore::jsonb into current_snapshot from public.impostazioni where chiave='lotti_web_v32_interfaccia' for update;
 old_version:=coalesce((current_snapshot->>'versione')::bigint,0);old_state:=coalesce(current_snapshot->'dati','{}');
 if p_versione<>old_version then return jsonb_build_object('conflitto',true,'versione',old_version); end if;
 -- Produzioni e prelievi già congelati non si cancellano tramite ripristino.
 for prior in select * from jsonb_array_elements(coalesce(old_state->'lots','[]')) loop
  select x into l from jsonb_array_elements(p_dati->'lots') x where x->>'id'=prior->>'id';
  if l is null or l is distinct from prior then raise exception 'Produzione congelata: usare uno storno documentato, non sostituire lo storico'; end if;
 end loop;
 for prior in select * from jsonb_array_elements(coalesce(old_state->'pieceMovements','[]')) loop
  if not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'pieceMovements','[]')) x where x=prior) then raise exception 'Prelievo colazioni storico non modificabile'; end if;
 end loop;
 -- Verifiche fisiche: origine nelle righe esistenti, nessuna quantità presunta dalla fattura.
 for r in select * from jsonb_array_elements(coalesce(p_dati->'verifiedReceipts','[]')) loop
  prior:=null;select x into prior from jsonb_array_elements(coalesce(old_state->'verifiedReceipts','[]')) x where x->>'stockKey'=r->>'stockKey';
  if r=prior then continue; end if;
  select fr.id,fr.fattura_id,f.soggetto_id,fr.descrizione,f.nota_credito,f.tipo_documento,fr.quantita as quantita_fattura into rr
   from public.fatture_righe fr join public.fatture f on f.id=fr.fattura_id
   where fr.id=nullif(r->>'sourceLineId','')::bigint and f.verso='ricevuta'
   and exists(select 1 from public.lotti_fornitori lf where lf.soggetto_id=f.soggetto_id and lf.stato='merce')
   and exists(select 1 from public.fornitori_anagrafica fa where fa.soggetto_id=f.soggetto_id and not coalesce(fa.escluso_magazzino,false) and not coalesce(fa.cessato,false));
  if not found or rr.nota_credito or rr.tipo_documento in ('TD04','TD08') or coalesce(rr.quantita_fattura,0)<=0 then raise exception 'Carico senza riga autorizzata: selezionare una fattura ImpresaSemplice corrente'; end if;
  q:=(r->>'quantity')::numeric;u:=r->>'unit';lottext:=btrim(r->>'actualLot');
  select upper(btrim(public.unita_dedotta(fr.descrizione,fr.unita_misura,fr.quantita))) into native_u from public.fatture_righe fr where fr.id=rr.id;
  native_factor:=case when native_u in ('KG','KGM') and u='kg' then 1 when native_u in ('G','GR') and u='kg' then 0.001 when native_u in ('L','LT','LITRI') and u='l' then 1 when native_u='ML' and u='l' then 0.001 when native_u in ('PZ','PEZZI','NR','N','CAD') and u='pz' then 1 else null end;
  if native_factor is not null and native_factor<>(r->>'nativeFactor')::numeric then raise exception 'La conversione non corrisponde alle unità della fattura'; end if;
  if q is null or q<0 or q<>round(q,3) or coalesce((r->>'nativeFactor')::numeric,0)<=0 or u not in ('kg','l','pz') or (u='pz' and q<>trunc(q)) or coalesce(lottext,'')='' or coalesce(btrim(r->>'operator'),'')='' or coalesce(btrim(r->>'evidence'),'')='' or (r->>'checkedOn')::date<>(now() at time zone 'Europe/Rome')::date then raise exception 'Verifica fisica incompleta o non odierna'; end if;
  select * into physical from public.lotti where web_chiave=r->>'stockKey' for update;
  if found and physical.quantita>0 and (physical.numero_lotto<>lottext or physical.unita<>u) then raise exception 'Rettificare a zero il residuo precedente prima di cambiare lotto o unità'; end if;
  if found then
   update public.lotti set quantita=q,numero_lotto=lottext,unita=u,data_ricezione=(r->>'checkedOn')::date,web_dati=r where id=physical.id;
  else
   insert into public.lotti(soggetto_id,fattura_id,riga_id,prodotto,numero_lotto,data_ricezione,quantita,unita,web_chiave,web_dati)
   values(rr.soggetto_id,rr.fattura_id,rr.id,rr.descrizione,lottext,(r->>'checkedOn')::date,q,u,r->>'stockKey',r);
  end if;
 end loop;
 -- Modifiche delle ricette note: estensione V32, senza distruggere gli ingredienti originali.
 for r in select * from jsonb_array_elements(p_dati->'recipes') loop
  recipe_uuid:=nullif(r#>>'{catalog,id}','')::uuid;if recipe_uuid is null then continue; end if;
  old_r:=null;select x into old_r from jsonb_array_elements(coalesce(old_state->'recipes','[]')) x where x#>>'{catalog,id}'=recipe_uuid::text;
  if (r->'localIngredients') is distinct from (old_r->'localIngredients') or (r->'localYieldKg') is distinct from (old_r->'localYieldKg') or (r->'localPieceWeight') is distinct from (old_r->'localPieceWeight') then
   select * into v_ric from public.ricette where id=recipe_uuid;
   if found then
    insert into public.ricettario_backup(ricetta_id,motivo,dati) values(recipe_uuid,'Modifica web app V32',to_jsonb(v_ric));
    update public.ricette set web_dati=jsonb_build_object('localIngredients',r->'localIngredients','localYieldKg',r->'localYieldKg','localPieceWeight',r->'localPieceWeight'),aggiornata_il=now() where id=recipe_uuid;
   end if;
  end if;
 end loop;
 -- Produzioni reali, inserite una sola volta col request_id V32.
 for l in select * from jsonb_array_elements(p_dati->'lots') loop
  if exists(select 1 from jsonb_array_elements(coalesce(old_state->'lots','[]')) x where x->>'id'=l->>'id') then continue; end if;
  recipe_uuid:=nullif((p_dati->'recipes'->(l->>'recipeIndex')::integer)#>>'{catalog,id}','')::uuid;
  if recipe_uuid is null or not exists(select 1 from public.ricette where id=recipe_uuid) then raise exception 'Ricetta storica non collegata: usare una ricetta del database verificata'; end if;
  if exists(select 1 from public.produzioni where request_id=(l->>'id')::uuid) then raise exception 'Produzione già presente: ricaricare l’archivio'; end if;
  if jsonb_array_length(coalesce(l->'traceRecords','[]'))=0 or (l->>'expiry')::date<(l->>'date')::date then raise exception 'Tracciabilità o scadenza assente'; end if;
  insert into public.produzioni(request_id,ricetta_id,quantita,unita,dosi,destinazione,modalita,data_produzione,scadenza,scadenza_stato,lotto_codice,operatore,web_dati)
  values((l->>'id')::uuid,recipe_uuid,(l->>'plannedYieldKg')::numeric,'kg',(l->>'plannedYieldKg')::numeric,'standard',case l->>'storage' when 'Frigorifero' then 'frigo' when 'Congelatore' then 'congelatore' else 'ambiente' end,(l->>'date')::date,(l->>'expiry')::date,'calcolata',l->>'internalCode',p_operatore,l) returning id into v_prod;
  for t in select * from jsonb_array_elements(l->'traceRecords') loop
   if t->>'source'='SENZA_FATTURA_ACQUA' and lower(btrim(t->>'canonical'))='acqua' then continue; end if;
   select * into physical from public.lotti where web_chiave=t->>'stockKey' for update;
   q:=(t->>'quantityConsumed')::numeric;u:=t->>'qtyUnit';
   if not found or q<>round(q,3) or physical.numero_lotto<>t->>'actualLot' or physical.unita<>u or physical.data_ricezione>(l->>'date')::date or q is null or q<=0 or physical.quantita<q or (u='pz' and q<>trunc(q)) then raise exception 'Lotto fisico o giacenza non verificati per %',t->>'canonical'; end if;
   if not exists(select 1 from public.fatture f join public.lotti_fornitori lf on lf.soggetto_id=f.soggetto_id join public.fornitori_anagrafica fa on fa.soggetto_id=f.soggetto_id where f.id=physical.fattura_id and lf.stato='merce' and not coalesce(fa.escluso_magazzino,false) and not coalesce(fa.cessato,false)) then raise exception 'Fornitore non più autorizzato'; end if;
   if physical.riga_id::text is distinct from t->>'erpSourceLineId' then raise exception 'Identità della riga fattura cambiata'; end if;
   native_factor:=(physical.web_dati->>'nativeFactor')::numeric;
   native_q:=q/nullif(native_factor,0);select public.unita_dedotta(fr.descrizione,fr.unita_misura,fr.quantita) into native_u from public.fatture_righe fr where fr.id=physical.riga_id;
   if native_q is null or native_q<=0 or native_q<>round(native_q,3) then raise exception 'Prelievo non rappresentabile nelle unità della fattura: verifica la conversione o la quantità (precisione 0,001 unità fattura)'; end if;
   update public.lotti set quantita=quantita-q where id=physical.id;
   insert into public.lotti_usi(lotto_id,data_uso,quantita,destinazione,nota) values(physical.id,(l->>'date')::date,q,'produzione',t::text);
   insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore,produzione_id)
   values(physical.riga_id,'scarico',native_q,native_u,'fifo','Web V32 · '||(l->>'internalCode'),(t->>'id')::uuid,p_operatore,v_prod);
   insert into public.produzioni_ingredienti(produzione_id,testo,richiesto_base,famiglia,esito,scaricato_quantita,scaricato_unita)
   values(v_prod,t->>'canonical',q,case u when 'kg' then 'massa' when 'l' then 'volume' else 'pezzi' end,'scaricato',q,u);
  end loop;
  counter:=counter+1;
 end loop;
 for b in select * from jsonb_array_elements(coalesce(p_dati->'pieceMovements','[]')) loop
  if exists(select 1 from jsonb_array_elements(coalesce(old_state->'pieceMovements','[]')) x where x->>'id'=b->>'id') then continue; end if;
  select * into physical from public.lotti where web_chiave=b->>'stockKey' for update;q:=(b->>'pieces')::numeric;
  if not found or q<>round(q,3) or physical.unita<>'pz' or physical.numero_lotto<>b->>'actualLot' or physical.data_ricezione>(b->>'serviceDate')::date or q is null or q<=0 or q<>trunc(q) or physical.quantita<q then raise exception 'Scarico colazioni senza giacenza fisica verificata'; end if;
  native_factor:=(physical.web_dati->>'nativeFactor')::numeric;native_q:=q/nullif(native_factor,0);select public.unita_dedotta(fr.descrizione,fr.unita_misura,fr.quantita) into native_u from public.fatture_righe fr where fr.id=physical.riga_id;
  if native_q is null or native_q<=0 or native_q<>round(native_q,3) then raise exception 'Conversione della confezione non rappresentabile con la precisione della riga fattura'; end if;
  update public.lotti set quantita=quantita-q where id=physical.id;
  insert into public.lotti_usi(lotto_id,data_uso,quantita,destinazione,nota) values(physical.id,(b->>'serviceDate')::date,q,'vendita',b::text);
  insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore)
  values(physical.riga_id,'scarico',native_q,native_u,'fifo','Web V32 · colazioni',(b->>'id')::uuid,p_operatore);
 end loop;
 insert into public.impostazioni(chiave,valore) values('lotti_web_v32_interfaccia',jsonb_build_object('versione',old_version+1,'dati',p_dati,'aggiornato_il',now())::text)
 on conflict(chiave) do update set valore=excluded.valore;
 return jsonb_build_object('versione',old_version+1,'produzioni_registrate',counter);
end $$;
