insert into public.albero_tabelle(tabella,ramo,ruolo,nota) values
('lotti_web_prelievi_pezzi','Magazzino, ricette e laboratorio','dati','Prelievi per prodotto normalizzato: idempotenza e storico'),
('lotti_web_codici_prodotto','Magazzino, ricette e laboratorio','dati','Codici associati al prodotto normalizzato e numero di pezzi') on conflict(tabella) do nothing;
-- Scarico al banco: nome normalizzato, tutti i fornitori, conteggio esatto in pezzi.
-- Non cambia le ammissioni dei fornitori ai lotti di produzione.
alter table public.magazzino_movimenti add column if not exists lotti_pezzi integer;
alter table public.magazzino_movimenti add column if not exists lotti_fattore numeric;
create table public.lotti_web_prelievi_pezzi (
 id uuid primary key, prodotto text not null, pezzi integer not null check(pezzi>0),
 risultato jsonb not null, operatore text not null, creato_il timestamptz not null default now()
);
alter table public.lotti_web_prelievi_pezzi enable row level security;
revoke all on public.lotti_web_prelievi_pezzi from public,anon,authenticated;
grant select,insert on public.lotti_web_prelievi_pezzi to service_role;
create table public.lotti_web_codici_prodotto (
 codice text primary key check(length(codice) between 1 and 128), prodotto text not null,
 pezzi integer not null check(pezzi between 1 and 1000), aggiornato_il timestamptz not null default now()
);
alter table public.lotti_web_codici_prodotto enable row level security;
revoke all on public.lotti_web_codici_prodotto from public,anon,authenticated;
grant select,insert,update on public.lotti_web_codici_prodotto to service_role;

-- Recupero dei nomi espliciti prima di qualsiasi regola. Queste regole coprono
-- solo bevande riconoscibili: formato/gusto/Zero restano separati.
create function public.lotti_web_nome_bevanda(p text) returns text
language plpgsql immutable set search_path='' as $$
declare d text:=upper(regexp_replace(coalesce(p,''),'[[:space:]]+',' ','g')); gusto text; formato text;
begin
 if d ~ '(BICCHIER|VUOT|CAUZION|RESO|SCONTO|OMAGGIO PUBBLICIT)' then return null; end if;
 if d ~ 'COCA[ -]*COLA|COCA ZERO' and d !~ 'CAFFEINA|LIGHT|CHERRY|VANIGLIA|VANILLA' then
  if d ~ 'LATTIN|SLEEK|BARATT|\mLAT\M|\mBR\M' then formato:='lattina';
  elsif d ~ 'VAP|VETRO' then formato:='vetro'; else return null; end if;
  if d !~ '(33[[:space:]]*CL|CL[ .]*33|0[.,]33)' then return null; end if;
  return 'Coca-Cola'||case when d like '%ZERO%' then ' Zero' else '' end||' '||formato||' 33 cl';
 end if;
 if d ~ '\mYOGA\M' and d !~ 'BRIK|PASSION|DIFESA|PET|100%' and d ~ '(200[[:space:]]*ML|ML[ .]*200|20[[:space:]]*CL|CL[ .]*20([^0-9]|$))' then
  gusto:=case when d ~ 'ARANCIA ROSSA|AR[ .]*ROSS' then 'arancia rossa'
   when d ~ 'MELA VERDE|M[ .]*VERDE' then 'mela verde'
   when d ~ '\mPERA\M' then 'pera' when d ~ 'PESCA' then 'pesca'
   when d ~ 'ALBICOC' then 'albicocca' when d ~ 'ANANAS' then 'ananas'
   when d ~ 'MIRTILL' then 'mirtillo' when d ~ 'POMPELMO' then 'pompelmo'
   when d ~ 'POMODORO' then 'pomodoro' when d ~ 'BANANA' then 'banana'
   when d ~ 'ARANCIA' then 'arancia' when d ~ 'A[.]?C[.]?E[.]?' then 'ACE' end;
  if gusto is not null then return 'Succo di frutta Yoga '||gusto||' 200 ml'; end if;
 end if;
 return null;
end $$;
create function public.lotti_web_fattore_pezzi(d text,u text) returns numeric
language plpgsql immutable set search_path='' as $$
declare un text:=upper(trim(coalesce(u,''))); m text[]; n numeric;
begin
 if un in ('PZ','PEZZI','NR','N','CAD','PCS') then return 1; end if;
 if un not in ('CT','CF','C5','CRT','CARTONE','CARTONI','CONF','CONFEZIONI','CAR','KAR') then return null; end if;
 -- La cifra DOPO x è il numero di pezzi; non usare 33 cl come moltiplicatore.
 m:=regexp_match(upper(d),'[X*×][[:space:]]*([0-9]{1,3})([^0-9.,]|$)');
 if m is not null then
  if substring(upper(d) from '[X*×][[:space:]]*[0-9]{1,3}[[:space:]]*(KG|GR|ML|CL)') is not null then return null; end if;
  n:=m[1]::numeric;if n between 1 and 1000 then return n; end if;
 end if;
 return null;
end $$;

create function public.lotti_web_righe_pezzi() returns table(
 riga_id bigint, prodotto text, nome text, descrizione text, fornitore text,
 data_fattura date, numero text, unita text, fattore numeric, acquistati numeric,
 disponibili numeric, fisico_id bigint, fisico_fattore numeric, fisico_unita text, stock_key text
) language sql stable security invoker set search_path='' as $$
 with base as (
 select fr.id,coalesce(nn.nome,public.lotti_web_nome_bevanda(fr.descrizione)) nome,
 fr.descrizione,s.denominazione,f.data,f.numero,fr.unita_misura,fr.quantita,
 public.lotti_web_fattore_pezzi(fr.descrizione,fr.unita_misura) fattore,
 l.id fisico_id,(l.web_dati->>'nativeFactor')::numeric nf,l.unita fu,l.web_chiave,l.quantita fq
 from public.fatture_righe fr join public.fatture f on f.id=fr.fattura_id join public.soggetti s on s.id=f.soggetto_id
 left join public.articoli_fornitore af on af.soggetto_id=s.id and af.chiave=public.lotti_chiave(fr.descrizione)
 left join public.nomi_nostri nn on nn.id=af.nome_nostro_id
 left join public.fornitori_anagrafica fa on fa.soggetto_id=s.id
 left join public.lotti l on l.riga_id=fr.id and l.web_chiave is not null
 where f.verso='ricevuta' and not coalesce(f.nota_credito,false) and coalesce(f.tipo_documento,'') not in ('TD04','TD08')
 and fr.quantita>0 and f.data<=(now() at time zone 'Europe/Rome')::date
 and not coalesce(fa.escluso_magazzino,false) and coalesce(af.stato,'')<>'escluso'
 ), saldo as (
 select b.*,b.quantita*b.fattore-coalesce((select sum((case when m.tipo='storno' then -1 else 1 end)*
 case when m.lotti_pezzi is not null then m.lotti_pezzi*b.fattore/nullif(m.lotti_fattore,0) else m.quantita*b.fattore end)
 from public.magazzino_movimenti m where m.riga_id=b.id),0) residuo from base b where b.nome is not null
 )
 select id,lower(trim(nome)),nome,descrizione,denominazione,data,numero,unita_misura,fattore,quantita*fattore,
 case when fattore is null then null when fisico_id is not null then greatest(0,least(residuo,fq/nullif(nf,0)*fattore)) else greatest(0,residuo) end,
 fisico_id,nf,fu,web_chiave from saldo
$$;

create function public.lotti_web_prodotti_pezzi(p_testo text default '',p_prodotto text default null,p_codice text default null) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare result jsonb; mapping jsonb;
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 if length(coalesce(p_testo,''))>100 then raise exception 'Ricerca troppo lunga'; end if;
 select jsonb_build_object('product',prodotto,'pieces',pezzi,'code',codice) into mapping from public.lotti_web_codici_prodotto where codice=p_codice;
 with gruppi as (
 select prodotto,min(nome) nome,coalesce(sum(acquistati),0) acquistati,
 coalesce(sum(floor(disponibili+0.00000001)),0) disponibili,
 count(*) filter(where fattore is null or disponibili is null) da_convertire,count(distinct fornitore) fornitori,
 md5(string_agg(concat_ws(':',riga_id,fattore,disponibili),',' order by riga_id)) revisione
 from public.lotti_web_righe_pezzi() group by prodotto
 ) select coalesce(jsonb_agg(to_jsonb(t)),'[]') into result from (
 select prodotto as key,nome as name,acquistati as purchased,disponibili as available,da_convertire as unresolved,fornitori as suppliers,revisione as revision
 from gruppi where (p_prodotto is null or prodotto=p_prodotto) and (p_codice is null or mapping is null or prodotto=mapping->>'product')
 and not exists(select 1 from regexp_split_to_table(lower(regexp_replace(trim(coalesce(p_testo,'')),'[^[:alnum:] ]',' ','g')),'[[:space:]]+') token
 where token<>'' and strpos(lower(regexp_replace(nome,'[^[:alnum:] ]',' ','g')),token)=0)
 order by nome limit 80) t;
 return jsonb_build_object('products',result,'mapping',mapping);
end $$;

create function public.lotti_web_associa_codice(p_codice text,p_prodotto text,p_pezzi integer) returns jsonb
language plpgsql security invoker set search_path='' as $$
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 if length(trim(coalesce(p_codice,''))) not between 1 and 128 or p_pezzi is null or p_pezzi not between 1 and 1000 then raise exception 'Codice o pezzi per codice non validi'; end if;
 if not exists(select 1 from public.lotti_web_righe_pezzi() where prodotto=p_prodotto) then raise exception 'Prodotto non presente'; end if;
 insert into public.lotti_web_codici_prodotto(codice,prodotto,pezzi) values(trim(p_codice),p_prodotto,p_pezzi)
 on conflict(codice) do update set prodotto=excluded.prodotto,pezzi=excluded.pezzi,aggiornato_il=now();
 return jsonb_build_object('saved',true);
end $$;

create function public.lotti_web_preleva_pezzi(p_id uuid,p_prodotto text,p_pezzi integer,p_revisione text,p_operatore text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare old public.lotti_web_prelievi_pezzi; summary jsonb; row record; restante integer:=p_pezzi; prendo integer; native numeric; physical_q numeric; result jsonb;
 allocations jsonb:='[]';snap jsonb;cons jsonb:='[]';physical public.lotti; movimento bigint; previous_native numeric; previous_pieces numeric;
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 if p_id is null or p_pezzi is null or p_pezzi not between 1 and 1000000 then raise exception 'Inserisci un numero intero positivo di pezzi'; end if;
 perform pg_advisory_xact_lock(hashtext('ceraldi_lotti_web_v32'));
 perform pg_advisory_xact_lock(hashtext('scarico_pezzi_'||p_id::text));
 select * into old from public.lotti_web_prelievi_pezzi where id=p_id;
 if found then
  if old.prodotto<>p_prodotto or old.pezzi<>p_pezzi then raise exception 'Identificativo già usato per un altro prelievo'; end if;
  return old.risultato;
 end if;
 lock table public.magazzino_movimenti in share row exclusive mode;
 perform 1 from public.fatture_righe where id in(select riga_id from public.lotti_web_righe_pezzi() where prodotto=p_prodotto) order by id for update;
 summary:=public.lotti_web_prodotti_pezzi('',p_prodotto,null)#>'{products,0}';
 if summary is null then raise exception 'Prodotto non trovato'; end if;
 if p_revisione is distinct from summary->>'revision' then raise exception 'Giacenza aggiornata da un altro movimento. Aggiorna il prodotto e ricontrolla i pezzi.'; end if;
 if (summary->>'available')::numeric<p_pezzi then raise exception 'Giacenza insufficiente: disponibili % pezzi',summary->>'available'; end if;
 for row in select * from public.lotti_web_righe_pezzi() where prodotto=p_prodotto and disponibili>=1 and fattore>0 order by data_fattura,riga_id loop
  exit when restante=0;prendo:=least(restante,floor(row.disponibili+0.00000001)::integer);
  -- La registrazione ERP conserva 3 decimali. La differenza cumulativa evita
  -- perdite a fine cartone; lotti_pezzi è sempre il conteggio esatto (es. 1/24).
  select coalesce(sum(lotti_pezzi),0),coalesce(sum(quantita),0) into previous_pieces,previous_native from public.magazzino_movimenti
  where riga_id=row.riga_id and lotti_pezzi is not null and lotti_fattore=row.fattore and tipo='scarico';
  native:=round((previous_pieces+prendo)/row.fattore,3)-previous_native;
  if native<=0 then raise exception 'Conversione non rappresentabile: verificare la confezione'; end if;
  if row.fisico_id is not null then
   select * into physical from public.lotti where id=row.fisico_id for update;
   physical_q:=prendo/row.fattore*row.fisico_fattore;
   if physical_q is null or physical_q<>round(physical_q,3) or physical.quantita<physical_q then raise exception 'Verifica la conversione in pezzi del lotto fisico di %',row.nome; end if;
   update public.lotti set quantita=quantita-physical_q where id=physical.id;
   insert into public.lotti_usi(lotto_id,data_uso,quantita,destinazione,nota) values(physical.id,(now() at time zone 'Europe/Rome')::date,physical_q,'vendita','Scarico pezzi '||p_id);
   cons:=cons||jsonb_build_object('id',gen_random_uuid(),'stockKey',row.stock_key,'erpSourceLineId',row.riga_id,'canonical',row.nome,'actualLot',physical.numero_lotto,'qtyUnit',row.fisico_unita,'quantityConsumed',physical_q,'kg',case when row.fisico_unita='kg' then physical_q else 0 end,'litres',case when row.fisico_unita='l' then physical_q else 0 end,'pieces',case when row.fisico_unita='pz' then physical_q else 0 end,'source','SCARICO_PEZZI','productionNumber','Scarico pezzi','recipe','Prelievo al banco','confirmedAt',now());
  end if;
  insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore,lotti_pezzi,lotti_fattore)
  values(row.riga_id,'scarico',native,row.unita,'fifo','Ceraldi Lotti · scarico pezzi',p_id,coalesce(p_operatore,'Titolare'),prendo,row.fattore) returning id into movimento;
  allocations:=allocations||jsonb_build_object('line',row.riga_id,'pieces',prendo,'supplier',row.fornitore,'invoice',row.numero,'date',row.data_fattura,'movement',movimento);
  restante:=restante-prendo;
 end loop;
 if restante<>0 then raise exception 'Giacenza cambiata: nessun prelievo registrato'; end if;
 if jsonb_array_length(cons)>0 then
  select valore::jsonb into snap from public.impostazioni where chiave='lotti_web_v32_interfaccia' for update;
  if snap is null then raise exception 'Archivio lotti non disponibile'; end if;
  snap:=jsonb_set(snap,'{dati,consumptions}',coalesce(snap#>'{dati,consumptions}','[]')||cons);
  snap:=jsonb_set(snap,'{versione}',to_jsonb((snap->>'versione')::bigint+1));
  update public.impostazioni set valore=snap::text where chiave='lotti_web_v32_interfaccia';
 end if;
 summary:=public.lotti_web_prodotti_pezzi('',p_prodotto,null)#>'{products,0}';
 result:=jsonb_build_object('id',p_id,'name',summary->>'name','pieces',p_pezzi,'product',summary,'allocations',allocations,'consumptions',cons,'version',snap->'versione');
 insert into public.lotti_web_prelievi_pezzi(id,prodotto,pezzi,risultato,operatore) values(p_id,p_prodotto,p_pezzi,result,coalesce(p_operatore,'Titolare'));
 return result;
end $$;
create function public.lotti_web_storico_pezzi() returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',risultato->>'name','pieces',pezzi,'at',creato_il) order by creato_il desc),'[]') from (select * from public.lotti_web_prelievi_pezzi order by creato_il desc limit 40) s
$$;
revoke all on function public.lotti_web_righe_pezzi(), public.lotti_web_prodotti_pezzi(text,text,text),public.lotti_web_preleva_pezzi(uuid,text,integer,text,text),public.lotti_web_associa_codice(text,text,integer),public.lotti_web_storico_pezzi() from public,anon,authenticated;
grant execute on function public.lotti_web_righe_pezzi(),public.lotti_web_prodotti_pezzi(text,text,text),public.lotti_web_preleva_pezzi(uuid,text,integer,text,text),public.lotti_web_associa_codice(text,text,integer),public.lotti_web_storico_pezzi() to service_role;
