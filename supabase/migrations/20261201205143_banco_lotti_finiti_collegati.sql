-- Trasferimento di prodotti finiti: non scrive magazzino_movimenti (ingredienti).
-- Le quantità provengono esclusivamente da produzioni registrate in riserve.
insert into public.albero_tabelle(tabella,ramo,ruolo,nota)
values('banco_invio_lotti','Magazzino, ricette e laboratorio','legame','Quantità di ciascun lotto finito trasferita al banco; lo storno è quello dell’invio, mai una seconda rettifica degli ingredienti')
on conflict(tabella) do nothing;
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota)
values ('banco_invio_lotti','invio_id','banco_invii','id','chiave esterna','Comando di trasferimento idempotente'),
 ('banco_invio_lotti','produzione_id','produzioni','id','chiave esterna','Lotto finito effettivamente allocato, senza associazioni storiche inventate')
on conflict(da_tabella,da_colonna) do nothing;
create table if not exists public.banco_invio_lotti (
 invio_id bigint not null references public.banco_invii(id),
 produzione_id bigint not null references public.produzioni(id),
 quantita numeric not null check(quantita>0 and quantita=round(quantita,3)),
 primary key(invio_id,produzione_id)
);
create index if not exists banco_invio_lotti_produzione on public.banco_invio_lotti(produzione_id);
alter table public.banco_invio_lotti enable row level security;
do $$ begin
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='banco_invio_lotti' and policyname='lettura_ammessi') then
  create policy lettura_ammessi on public.banco_invio_lotti for select to authenticated using ((select public.ammesso()));
 end if;
end $$;
grant select on public.banco_invio_lotti to authenticated;

create or replace view public.banco_lotti_disponibili with(security_invoker=true) as
select p.id as produzione_id,p.ricetta_id,p.lotto_codice,p.data_produzione,p.scadenza,p.scadenza_stato,p.unita,p.quantita,
 p.quantita-coalesce((select sum(a.quantita) from public.banco_invio_lotti a join public.banco_invii i on i.id=a.invio_id where a.produzione_id=p.id and i.annullato_il is null),0) as disponibile
from public.produzioni p where p.stato='registrata' and p.destinazione='riserve';
grant select on public.banco_lotti_disponibili to authenticated;

create or replace function public.banco_invia(p_ricetta uuid,p_quantita numeric,p_unita text,p_data date,p_origine text,p_chiave uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare precedente public.banco_invii; v_id bigint; lotto record; residuo numeric; preleva numeric; lotti jsonb:='[]';
begin
 if not coalesce(public.ammesso(),false) then raise exception 'accesso non consentito'; end if;
 if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
 perform pg_advisory_xact_lock(hashtext('banco_comando_'||p_chiave::text));
 select * into precedente from public.banco_invii where chiave=p_chiave;
 if found then
  if (precedente.ricetta_id,precedente.quantita,precedente.unita,precedente.data,precedente.origine) is distinct from
     (p_ricetta,p_quantita,p_unita,p_data,p_origine) then raise exception 'La chiave appartiene a un passaggio diverso'; end if;
  return jsonb_build_object('esito',case when precedente.annullato_il is null then 'gia_registrato' else 'gia_annullato' end,'id',precedente.id);
 end if;
 if p_quantita is null or p_quantita::text in ('NaN','Infinity','-Infinity') or p_quantita<=0 or p_quantita<>round(p_quantita,3) then raise exception 'la quantità deve essere positiva (al massimo tre decimali)'; end if;
 if p_unita is null or p_unita not in ('pz','kg') then raise exception 'unità non valida'; end if;
 if p_origine is null or p_origine not in ('riserve','manuale') then raise exception 'origine non valida'; end if;
 if p_data is null or p_data>(now() at time zone 'Europe/Rome')::date then raise exception 'la data non può essere nel futuro'; end if;
 if not exists(select 1 from public.ricette where id=p_ricetta and not coalesce(semilavorato,false)) then raise exception 'ricetta finita inesistente'; end if;
 -- Una sola allocazione/chiusura per ricetta alla volta, anche su giorni diversi.
 perform pg_advisory_xact_lock(hashtext('banco_ricetta_'||p_ricetta::text));
 if exists(select 1 from public.banco_vendite where data=p_data and ricetta_id=p_ricetta and unita=p_unita) then raise exception 'Giornata già chiusa per questo prodotto: non si possono aggiungere passaggi alla chiusura registrata'; end if;
 insert into public.banco_invii(data,ricetta_id,quantita,unita,origine,chiave,operatore)
 values(p_data,p_ricetta,p_quantita,p_unita,p_origine,p_chiave,coalesce(auth.jwt()->>'email','sistema')) returning id into v_id;
 residuo:=p_quantita;
 -- FIFO dei lotti reali. Scadenza ignota resta esplicita: non viene inventata.
 for lotto in select p.* from public.produzioni p
  where p.ricetta_id=p_ricetta and p.unita=p_unita and p.destinazione='riserve' and p.stato='registrata'
   and p.data_produzione<=p_data and (p.scadenza is null or p.scadenza>=p_data)
  order by p.data_produzione,p.id for update
 loop
  select least(residuo,lotto.quantita-coalesce(sum(a.quantita),0)) into preleva
   from public.banco_invio_lotti a join public.banco_invii i on i.id=a.invio_id
   where a.produzione_id=lotto.id and i.annullato_il is null;
  if preleva>0 then
   insert into public.banco_invio_lotti(invio_id,produzione_id,quantita) values(v_id,lotto.id,preleva);
   lotti:=lotti||jsonb_build_array(jsonb_build_object('lotto',lotto.lotto_codice,'quantita',preleva,'scadenza',lotto.scadenza,'scadenza_stato',lotto.scadenza_stato));
   residuo:=residuo-preleva;
  end if;
  exit when residuo=0;
 end loop;
 if residuo>0 then raise exception 'Riserve insufficienti: disponibili % % alla data scelta. Registra prima la produzione effettiva',p_quantita-residuo,p_unita; end if;
 return jsonb_build_object('esito','registrato','id',v_id,'lotti',lotti);
end $$;

create or replace function public.banco_invio_annulla(p_id bigint,p_motivo text)
returns void language plpgsql security definer set search_path='' as $$
declare inv public.banco_invii;
begin
 if not coalesce(public.ammesso(),false) then raise exception 'accesso non consentito'; end if;
 if btrim(coalesce(p_motivo,''))='' then raise exception 'scrivi perché annulli'; end if;
 select * into inv from public.banco_invii where id=p_id;
 if not found then raise exception 'invio inesistente'; end if;
 perform pg_advisory_xact_lock(hashtext('banco_ricetta_'||inv.ricetta_id::text));
 select * into inv from public.banco_invii where id=p_id for update;
 if inv.annullato_il is not null then return; end if;
 if exists(select 1 from public.banco_vendite where data=inv.data and ricetta_id=inv.ricetta_id and unita=inv.unita) then raise exception 'Giornata già chiusa: il passaggio non può essere annullato senza rettificare la chiusura'; end if;
 update public.banco_invii set annullato_il=clock_timestamp(),annullato_motivo=btrim(p_motivo) where id=p_id;
end $$;

-- Tutti i writer di produzione rispettano il legame, inclusi annullamenti.
-- La transazione di annullamento ingredienti viene interamente annullata in caso di blocco.
create or replace function public.produzione_proteggi_lotti_banco()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' then
  if new.destinazione='banco' then
   perform pg_advisory_xact_lock(hashtext('banco_ricetta_'||new.ricetta_id::text));
   if exists(select 1 from public.banco_vendite where data=new.data_produzione and ricetta_id=new.ricetta_id and unita=new.unita) then
    raise exception 'Produzione al banco con giornata già chiusa';
   end if;
  end if;
  return new;
 end if;
 if (new.ricetta_id,new.quantita,new.unita,new.destinazione,new.stato,new.data_produzione) is distinct from
    (old.ricetta_id,old.quantita,old.unita,old.destinazione,old.stato,old.data_produzione)
    and exists(select 1 from public.banco_invio_lotti a join public.banco_invii i on i.id=a.invio_id where a.produzione_id=old.id and i.annullato_il is null) then
  raise exception 'Lotto già trasferito al banco: annulla prima i passaggi collegati';
 end if;
 if old.destinazione='banco' and (new.stato,new.quantita,new.destinazione,new.ricetta_id,new.unita,new.data_produzione) is distinct from
   (old.stato,old.quantita,old.destinazione,old.ricetta_id,old.unita,old.data_produzione)
   and exists(select 1 from public.banco_vendite where data=old.data_produzione and ricetta_id=old.ricetta_id and unita=old.unita) then
  raise exception 'Produzione al banco con giornata già chiusa';
 end if;
 if new.destinazione='banco' and (new.stato,new.quantita,new.destinazione,new.ricetta_id,new.unita,new.data_produzione) is distinct from
   (old.stato,old.quantita,old.destinazione,old.ricetta_id,old.unita,old.data_produzione) then
  -- UPDATE possiede già il row lock: non aspettare un writer che potrebbe aspettare questa riga.
  if not pg_try_advisory_xact_lock(hashtext('banco_ricetta_'||new.ricetta_id::text)) then
   raise exception 'Operazione banco concorrente: riprova la modifica della produzione';
  end if;
  if exists(select 1 from public.banco_vendite where data=new.data_produzione and ricetta_id=new.ricetta_id and unita=new.unita) then
   raise exception 'Produzione al banco con giornata già chiusa';
  end if;
 end if;
 return new;
end $$;
create or replace trigger produzione_lotti_banco before insert or update on public.produzioni for each row execute function public.produzione_proteggi_lotti_banco();

create or replace function public.banco_chiusura_registra(p_data date,p_ricetta uuid,p_unita text,p_venduti numeric,p_nota text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_mand numeric;
begin
 if not coalesce(public.ammesso(),false) then raise exception 'accesso non consentito'; end if;
 if p_data is null or p_data>(now() at time zone 'Europe/Rome')::date then raise exception 'la data non può essere nel futuro'; end if;
 if p_venduti is null or p_venduti::text in ('NaN','Infinity','-Infinity') or p_venduti<0 or p_venduti<>round(p_venduti,3) then raise exception 'scrivi quanti ne hai venduti (zero o più)'; end if;
 perform pg_advisory_xact_lock(hashtext('banco_ricetta_'||p_ricetta::text));
 -- Blocca anche la produzione diretta contro un annullamento concorrente.
 perform 1 from public.produzioni where ricetta_id=p_ricetta and destinazione='banco' and data_produzione=p_data order by id for update;
 select mandati into v_mand from public.banco_giornata where data=p_data and ricetta_id=p_ricetta and unita=p_unita;
 if v_mand is null then raise exception 'in quel giorno non risulta nessun invio al banco di questo prodotto'; end if;
 if p_venduti>v_mand then raise exception 'ne hai venduti più di quanti ne hai mandati (%): registra prima il passaggio mancante',v_mand; end if;
 insert into public.banco_vendite(data,ricetta_id,unita,mandati,venduti,scarto,nota,operatore)
 values(p_data,p_ricetta,p_unita,v_mand,p_venduti,v_mand-p_venduti,nullif(btrim(p_nota),''),coalesce(auth.jwt()->>'email','sistema'))
 on conflict(data,ricetta_id,unita) do update set mandati=excluded.mandati,venduti=excluded.venduti,scarto=excluded.scarto,nota=excluded.nota,operatore=excluded.operatore,registrato_il=now();
 return jsonb_build_object('esito','registrato','mandati',v_mand,'venduti',p_venduti,'scarto',v_mand-p_venduti);
end $$;

insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,lavori,tabelle,viste,pagine,associazione,aggiornato_il)
values('banco-lotti-finiti','Magazzino, ricette e laboratorio','Disponibilità delle riserve e lotti finiti trasferiti al banco',
 'Produzioni effettivamente registrate con destinazione riserve; invii al banco e relativi annullamenti',
 'banco_lotti_disponibili; banco_invio_lotti; banco_giornata_elenco',
 array['banco_invia','banco_invio_annulla','banco_chiusura_registra','produzione_proteggi_lotti_banco'],
 'produzioni, banco_invii, banco_invio_lotti, banco_vendite',
 'banco_lotti_disponibili, banco_giornata, banco_giornata_elenco',
 'Vendite al banco; Lotti e produzioni',
 'FK invio_id e produzione_id; FIFO per data produzione e ID, soltanto lotti della stessa ricetta e unità. Saldo finiti al netto degli invii attivi, annullamento conserva il legame e restituisce disponibilità. Nessuna associazione retroattiva inventata, nessuna conversione di unità o secondo scarico degli ingredienti. Produzioni dirette al banco contate una sola volta dalla vista esistente. Scadenza ignota indicata da verificare. Chiave idempotente e chiusure protette da variazioni dei passaggi.',now())
on conflict(chiave) do update set gruppo=excluded.gruppo,dato=excluded.dato,arriva_da=excluded.arriva_da,
 si_legge_da=excluded.si_legge_da,lavori=excluded.lavori,tabelle=excluded.tabelle,viste=excluded.viste,pagine=excluded.pagine,
 associazione=excluded.associazione,aggiornato_il=excluded.aggiornato_il;
