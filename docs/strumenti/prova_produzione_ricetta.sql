-- Riproduce l'intero ciclo con funzioni e tabelle temporanee. Nessuna sequence aziendale viene usata.
begin;
set local statement_timeout='25s';
create temp table ricette as select * from public.ricette with no data;
create temp table ricette_ingredienti as select * from public.ricette_ingredienti with no data;
create temp table ricette_basi as select * from public.ricette_basi with no data;
create temp table nomi_nostri as select * from public.nomi_nostri with no data;
create temp table conservazione_durate as select * from public.conservazione_durate with no data;
create temp table nomi_nostri_conversioni as select * from public.nomi_nostri_conversioni with no data;
create temp table lotti_iniziali as select * from public.magazzino_lotti with no data;
create temp table magazzino_movimenti as select * from public.magazzino_movimenti with no data;
create temp table produzioni as select * from public.produzioni with no data;
alter table pg_temp.produzioni alter column id set not null;
alter table pg_temp.produzioni alter column id add generated always as identity;
create temp table produzioni_ingredienti as select * from public.produzioni_ingredienti with no data;
create temp view magazzino_lotti as select l.riga_id,l.numero,l.data_fattura,l.fornitore,l.descrizione,l.nome_nostro_id,l.lotto_fornitore,l.unita,
   l.giacenza-coalesce((select sum(case when m.tipo='storno' then -m.quantita else m.quantita end) from pg_temp.magazzino_movimenti m where m.riga_id=l.riga_id),0) giacenza
   from pg_temp.lotti_iniziali l;
create function pg_temp.ammesso() returns boolean language sql as 'select true';
do $copia$
declare sorgente text; codice text; nome text;
begin
  foreach sorgente in array array['public.produzione_dosi','lotti_interno.distinta','lotti_interno.fattore_lotto','public.produzione_piano','lotti_interno.conferma','public.produzione_conferma_piano','public.produzione_annulla'] loop
    select pg_get_functiondef(p.oid) into strict codice from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname||'.'||p.proname=sorgente;
    codice:=replace(codice,'lotti_interno.','pg_temp.');
    foreach nome in array array['ammesso','produzione_dosi','produzione_piano','produzione_conferma_piano','produzione_annulla','ricette','ricette_ingredienti','ricette_basi','nomi_nostri','conservazione_durate','nomi_nostri_conversioni','magazzino_lotti','magazzino_movimenti','produzioni','produzioni_ingredienti'] loop
      codice:=regexp_replace(codice,'public\.'||nome||'\M','pg_temp.'||nome,'g');
    end loop;
    if regexp_replace(codice,'public\.(unita_famiglia|unita_fattore|lotto_base|produzione_scadenza)\M','','g') ~ 'public\.' then raise exception 'Rivedere i riferimenti prima del collaudo'; end if;
    execute codice;
  end loop;
end $copia$;
do $test$
declare b uuid:=gen_random_uuid(); r uuid:=gen_random_uuid(); n uuid:=gen_random_uuid(); comando uuid:=gen_random_uuid(); oggi date:=current_date;
  piano jsonb; esito jsonb; i jsonb; scelte jsonb; blocco boolean:=false;
begin
  insert into pg_temp.ricette(id,nome,porzioni,dosi_base,nascosta,extra_per) values(b,'Impasto',10,1,false,'dose');
  insert into pg_temp.ricette(id,nome,base_id,porzioni,dosi_base,nascosta,extra_per) values(r,'Variante',b,10,1,false,'pezzo');
  insert into pg_temp.nomi_nostri(id,nome,illimitato) values(n,'Farina',false);
  insert into pg_temp.ricette_ingredienti(id,ricetta_id,ordine,testo,nome_nostro_id,quantita,unita)
     values(1,b,1,'Farina base',n,100,'g'),(2,r,1,'Farina extra',n,2,'g'),(3,b,2,'acqua',null,10,'ml');
  insert into pg_temp.lotti_iniziali(riga_id,numero,data_fattura,fornitore,descrizione,nome_nostro_id,lotto_fornitore,unita,giacenza)
     values(11,'F1',oggi-2,'A','Farina',n,'L1','kg',0.08),(12,'F2',oggi-1,'B','Farina',n,'L2','kg',0.20);
  piano:=pg_temp.produzione_piano(r,10,'pz','frigo',oggi,null,'{}'); i:=piano#>'{ingredienti,0}';
  if (i->>'richiesto_base')::numeric<>120 or jsonb_array_length(i->'prelievi')<>2 or i#>>'{prelievi,0,riga}'<>'11' then raise exception 'FIFO / base più extra errati: %',i; end if;
  scelte:=jsonb_build_object(i->>'chiave',jsonb_build_object('lotto',12,'quantita',110));
  piano:=pg_temp.produzione_piano(r,10,'pz','frigo',oggi,null,scelte);
  if piano#>>'{ingredienti,0,prelievi,0,riga}'<>'12' or (piano#>>'{ingredienti,0,prelievi,0,base}')::numeric<>110 then raise exception 'Scelta effettiva errata'; end if;
  update pg_temp.lotti_iniziali set giacenza=0.15 where riga_id=12;
  begin perform pg_temp.produzione_conferma_piano(comando,r,10,'pz','riserve','frigo',oggi,null,scelte,piano->>'impronta');
  exception when others then if sqlerrm not like 'Giacenze,%' then raise; end if; blocco:=true; end;
  if not blocco or exists(select from pg_temp.produzioni) then raise exception 'Anteprima superata accettata'; end if;
  piano:=pg_temp.produzione_piano(r,10,'pz','frigo',oggi,null,scelte);
  esito:=pg_temp.produzione_conferma_piano(comando,r,10,'pz','riserve','frigo',oggi,null,scelte,piano->>'impronta');
  if esito->>'esito'<>'registrata' or (select count(*) from pg_temp.magazzino_movimenti)<>1 or not exists(select from pg_temp.magazzino_movimenti where riga_id=12 and quantita=.11 and produzione_id=(esito->>'id')::bigint) then raise exception 'Movimenti errati'; end if;
  if pg_temp.produzione_conferma_piano(comando,r,10,'pz','riserve','frigo',oggi,null,scelte,piano->>'impronta')->>'esito'<>'gia_registrata' then raise exception 'Conferma ripetuta'; end if;
  perform pg_temp.produzione_annulla((esito->>'id')::bigint,'prova');
  if (select giacenza from pg_temp.magazzino_lotti where riga_id=12)<>.15 then raise exception 'Storno errato'; end if;
  update pg_temp.ricette set porzioni=null where id=b;
  piano:=pg_temp.produzione_piano(b,2,'kg','frigo',oggi,1,'{}');
  if (piano#>>'{ingredienti,0,richiesto_base}')::numeric<>100 then raise exception 'Dosi misurate errate'; end if;
end $test$;
rollback;
