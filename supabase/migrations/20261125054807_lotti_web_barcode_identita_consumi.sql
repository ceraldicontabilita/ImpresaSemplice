-- Conserva le destinazioni esistenti e ammette il nuovo prelievo tracciato.
alter table public.lotti_usi drop constraint lotti_usi_destinazione_check;
alter table public.lotti_usi add constraint lotti_usi_destinazione_check check (destinazione in ('produzione','vendita','scarto','scarico barcode'));
-- Identità commerciale senza suffisso lotto; formato e fornitore restano distinti.
create or replace function public.lotti_web_barcode_prodotto(p_iva text,p_descrizione text) returns text
language sql immutable strict set search_path='' as $key$
 select regexp_replace(upper(btrim(p_iva)),'[^A-Z0-9]','','g') || '|' ||
 lower(regexp_replace(normalize(btrim(regexp_replace(btrim(p_descrizione),'\s+(L\s*[.,:]?|LOTTO)\s*(N[°.º]?\s*)?[[:digit:]][[:alnum:]./ -]*$','','i')),NFKC),'\s+',' ','g'))
$key$;
-- Scarico da barcode in Ceraldi Lotti: solo lotti fisici verificati e fatture ammesse.
select pg_advisory_xact_lock(hashtext('ceraldi_lotti_web_v32'));
create or replace function public.lotti_web_v32_salva(p_versione bigint,p_dati jsonb,p_operatore text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare current_snapshot jsonb; old_state jsonb; old_version bigint; r jsonb; prior jsonb; l jsonb; t jsonb; b jsonb; w jsonb; rr record; physical public.lotti; v_prod bigint; recipe_uuid uuid; old_r jsonb; q numeric; u text; stock text; lottext text; v_ric public.ricette; counter integer:=0; native_q numeric; native_u text; native_factor numeric; total_q numeric; barcode_map jsonb;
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
 -- Scarichi rapidi da barcode: evento e decremento sono atomici e ripetibili senza duplicare.
 for prior in select * from jsonb_array_elements(coalesce(old_state->'quickWithdrawals','[]')) loop
  if not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'quickWithdrawals','[]')) x where x=prior) then raise exception 'Scarico barcode storico non modificabile'; end if;
 end loop;
 -- Il saldo visualizzato usa gli stessi consumi degli eventi barcode.
 if jsonb_typeof(coalesce(p_dati->'quickWithdrawals','[]')) is distinct from 'array'
 or jsonb_typeof(coalesce(p_dati->'barcodeAssociations','[]')) is distinct from 'array'
 or jsonb_typeof(coalesce(p_dati->'consumptions','[]')) is distinct from 'array' then raise exception 'Archivio barcode non valido'; end if;
 if exists(select 1 from jsonb_array_elements(coalesce(p_dati->'quickWithdrawals','[]')) x group by x->>'id' having count(*)>1 or x->>'id' is null)
 or exists(select 1 from jsonb_array_elements(coalesce(p_dati->'barcodeAssociations','[]')) x group by x->>'code' having count(*)>1 or x->>'code' is null)
 or exists(select 1 from jsonb_array_elements(coalesce(p_dati->'quickWithdrawals','[]')) e cross join lateral jsonb_array_elements(e->'allocations') a group by a->>'id' having count(*)>1 or a->>'id' is null)
 then raise exception 'Identificativi barcode duplicati o mancanti'; end if;
 for prior in select * from jsonb_array_elements(coalesce(old_state->'consumptions','[]')) x where x->>'source'='SCARICO_BARCODE' loop
  if not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'consumptions','[]')) x where x=prior) then raise exception 'Consumo barcode storico non modificabile'; end if;
 end loop;
 for w in select * from jsonb_array_elements(coalesce(p_dati->'quickWithdrawals','[]')) loop
  if jsonb_typeof(w->'allocations') is distinct from 'array' or jsonb_array_length(w->'allocations')=0 then raise exception 'Allocazioni barcode mancanti'; end if;
  for t in select * from jsonb_array_elements(w->'allocations') loop
   if (select count(*) from jsonb_array_elements(coalesce(p_dati->'consumptions','[]')) c where c->>'id'=t->>'id')<>1
   or not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'consumptions','[]')) c where c->>'id'=t->>'id' and c @> t and c->>'source'='SCARICO_BARCODE') then raise exception 'Consumi e scarico barcode non corrispondono'; end if;
  end loop;
 end loop;
 if exists(select 1 from jsonb_array_elements(coalesce(p_dati->'consumptions','[]')) c where c->>'source'='SCARICO_BARCODE' and not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'quickWithdrawals','[]')) e cross join lateral jsonb_array_elements(e->'allocations') a where a->>'id'=c->>'id')) then raise exception 'Consumo barcode senza evento'; end if;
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
    update public.ricette set web_dati=coalesce(web_dati,'{}'::jsonb)||jsonb_build_object('localIngredients',r->'localIngredients','localYieldKg',r->'localYieldKg','localPieceWeight',r->'localPieceWeight'),aggiornata_il=now() where id=recipe_uuid;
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
 for w in select * from jsonb_array_elements(coalesce(p_dati->'quickWithdrawals','[]')) loop
  if exists(select 1 from jsonb_array_elements(coalesce(old_state->'quickWithdrawals','[]')) x where x->>'id'=w->>'id') then continue; end if;
  barcode_map:=null;select x into barcode_map from jsonb_array_elements(coalesce(p_dati->'barcodeAssociations','[]')) x where x->>'code'=w->>'barcode';
  if barcode_map is null or coalesce(btrim(barcode_map->>'sourceVat'),'')='' or coalesce(btrim(barcode_map->>'sourceDescription'),'')=''
   or coalesce(barcode_map->>'packageType','') not in ('Bottiglia / pezzo','Collo','Cartone')
   or coalesce(barcode_map->>'unit','') not in ('kg','l','pz')
   or coalesce((barcode_map->>'perScan')::numeric,0)::text in ('NaN','Infinity','-Infinity') or coalesce((barcode_map->>'perScan')::numeric,0)<=0 or (barcode_map->>'perScan')::numeric<>round((barcode_map->>'perScan')::numeric,3)
   or coalesce(w->>'unit','') not in ('kg','l','pz') or w->>'date' is null or w->>'quantity' is null or w->>'id' is null
   or (barcode_map->>'perScan')::numeric is distinct from (w->>'perScan')::numeric
  then raise exception 'Associazione barcode incompleta o formato non valido'; end if;
  if jsonb_typeof(w->'allocations')<>'array' or jsonb_array_length(coalesce(w->'allocations','[]'))=0 or coalesce(btrim(w->>'canonical'),'')='' or coalesce(btrim(w->>'barcode'),'')='' or w->>'unit' not in ('kg','l','pz') or coalesce((w->>'scanCount')::numeric,0)<=0 or (w->>'scanCount')::numeric<>trunc((w->>'scanCount')::numeric) or (w->>'date')::date<>(now() at time zone 'Europe/Rome')::date then raise exception 'Scarico barcode incompleto o non odierno'; end if;
  if not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'barcodeAssociations','[]')) x where x->>'code'=w->>'barcode' and lower(btrim(x->>'canonical'))=lower(btrim(w->>'canonical')) and x->>'unit'=w->>'unit' and x->>'packageType'=w->>'packageType' and (x->>'perScan')::numeric>0) then raise exception 'Barcode non associato al nome canonico o confezione non corrispondente'; end if;
  select sum((x->>'quantityConsumed')::numeric) into total_q from jsonb_array_elements(w->'allocations') x;
  if total_q is null or total_q<>(w->>'quantity')::numeric or total_q<>(w->>'scanCount')::numeric*(select (x->>'perScan')::numeric from jsonb_array_elements(p_dati->'barcodeAssociations') x where x->>'code'=w->>'barcode' limit 1) or exists(select 1 from jsonb_array_elements(w->'allocations') x where x->>'canonical' is distinct from w->>'canonical' or x->>'barcode' is distinct from w->>'barcode' or x->>'qtyUnit' is distinct from w->>'unit') then raise exception 'Quantità o righe allocate non corrispondono alla scansione'; end if;
  for t in select * from jsonb_array_elements(w->'allocations') loop
   select * into physical from public.lotti where web_chiave=t->>'stockKey' for update;
   q:=(t->>'quantityConsumed')::numeric;u:=t->>'qtyUnit';lottext:=btrim(t->>'actualLot');
   if not found or physical.riga_id is null or physical.numero_lotto is distinct from lottext or physical.unita is distinct from u or physical.data_ricezione>(w->>'date')::date or q is null or q::text in ('NaN','Infinity','-Infinity') or q<=0 or q<>round(q,3) or (u='pz' and q<>trunc(q)) or u not in ('kg','l','pz') or physical.quantita<q then raise exception 'Giacenza fisica o lotto non disponibile per lo scarico barcode'; end if;
   if not exists(select 1 from public.fatture f join public.lotti_fornitori lf on lf.soggetto_id=f.soggetto_id join public.fornitori_anagrafica fa on fa.soggetto_id=f.soggetto_id where f.id=physical.fattura_id and f.verso='ricevuta' and lf.stato='merce' and not coalesce(fa.escluso_magazzino,false) and not coalesce(fa.cessato,false)) then raise exception 'Fornitore non più autorizzato per lo scarico barcode'; end if;
   if physical.riga_id::text is distinct from t->>'erpSourceLineId' then raise exception 'Riga fattura non corrispondente al lotto fisico'; end if;
   if t->>'canonical' is distinct from w->>'canonical' or t->>'barcode' is distinct from w->>'barcode' or not exists(select 1 from jsonb_array_elements(coalesce(p_dati->'lines','[]')) src where src->>'erpSourceLineId'=physical.riga_id::text and src->>'decision'='AMMESSO' and lower(btrim(src->>'canonical'))=lower(btrim(w->>'canonical')) and public.lotti_web_barcode_prodotto(src->>'vat',src->>'description')=public.lotti_web_barcode_prodotto(barcode_map->>'sourceVat',barcode_map->>'sourceDescription')) then raise exception 'Prodotto canonico non autorizzato per questo barcode'; end if;
   if exists(
    select 1 from public.lotti older
    join public.fatture fo on fo.id=older.fattura_id
    join public.fatture fs on fs.id=physical.fattura_id
    where older.id<>physical.id and older.web_chiave is not null and older.riga_id is not null
     and older.quantita>0 and older.unita=u
     and (fo.data,older.riga_id)<(fs.data,physical.riga_id)
     and exists(select 1 from jsonb_array_elements(coalesce(p_dati->'lines','[]')) src where src->>'erpSourceLineId'=older.riga_id::text and src->>'decision'='AMMESSO' and lower(btrim(src->>'canonical'))=lower(btrim(w->>'canonical')) and public.lotti_web_barcode_prodotto(src->>'vat',src->>'description')=public.lotti_web_barcode_prodotto(barcode_map->>'sourceVat',barcode_map->>'sourceDescription'))
     and exists(select 1 from public.lotti_fornitori lf join public.fornitori_anagrafica fa on fa.soggetto_id=lf.soggetto_id where lf.soggetto_id=fo.soggetto_id and lf.stato='merce' and not coalesce(fa.escluso_magazzino,false) and not coalesce(fa.cessato,false))
   ) then raise exception 'FIFO non rispettato: esiste un lotto fattura più vecchio ancora disponibile'; end if;
   native_factor:=(physical.web_dati->>'nativeFactor')::numeric;native_q:=q/nullif(native_factor,0);
   select public.unita_dedotta(fr.descrizione,fr.unita_misura,fr.quantita) into native_u from public.fatture_righe fr where fr.id=physical.riga_id;
   if native_q is null or native_q<=0 or native_q<>round(native_q,3) then raise exception 'Quantità barcode non rappresentabile nella riga fattura'; end if;
   update public.lotti set quantita=quantita-q where id=physical.id;
   insert into public.lotti_usi(lotto_id,data_uso,quantita,destinazione,nota) values(physical.id,(w->>'date')::date,q,'scarico barcode',t::text);
   insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore)
   values(physical.riga_id,'scarico',native_q,native_u,'fifo','Web V32 · barcode '||(w->>'barcode'),(t->>'id')::uuid,p_operatore);
  end loop;
 end loop;
 insert into public.impostazioni(chiave,valore) values('lotti_web_v32_interfaccia',jsonb_build_object('versione',old_version+1,'dati',p_dati,'aggiornato_il',now())::text)
 on conflict(chiave) do update set valore=excluded.valore;
 return jsonb_build_object('versione',old_version+1,'produzioni_registrate',counter);
end $$;
