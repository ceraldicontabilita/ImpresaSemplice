insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values
 ('banco_consumi','Magazzino, ricette e laboratorio','dati','Consumi effettivi del Menu e B&B, con eventuale storno'),
 ('banco_consumo_lotti','Magazzino, ricette e laboratorio','legame','Lotti di prodotto finito prelevati al banco')
on conflict do nothing;

insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values
 ('banco_consumi','ordine_riga_id','menu_ordini_righe','id','chiave esterna','Riga consegnata del Menu'),
 ('banco_consumi','asporto_riga_id','bb_asporto_righe','id','chiave esterna','Riga ritirata dal B&B'),
 ('banco_consumi','voucher_id','bb_voucher','id','chiave esterna','QR consumato al banco'),
 ('banco_consumi','prodotto_id','prodotti','id','chiave esterna','Prodotto effettivamente consegnato'),
 ('banco_consumo_lotti','consumo_id','banco_consumi','id','chiave esterna','Consumo del prodotto finito'),
 ('banco_consumo_lotti','produzione_id','produzioni','id','chiave esterna','Lotto finito e origine degli ingredienti'),
 ('banco_consumo_lotti','invio_id','banco_invii','id','chiave esterna','Eventuale trasferimento dalle riserve')
on conflict do nothing;

create table public.banco_consumi (
 id uuid primary key default gen_random_uuid(),
 ordine_riga_id bigint unique references public.menu_ordini_righe(id),
 asporto_riga_id bigint unique references public.bb_asporto_righe(id),
 voucher_id uuid references public.bb_voucher(id),
 prodotto_id bigint references public.prodotti(id),
 nome text not null,
 pezzi integer check (pezzi > 0),
 esito text not null check (esito in ('lotto_finito','magazzino','da_collegare')),
 data date not null,
 operatore text not null,
 creato_il timestamptz not null default now(),
 annullato_il timestamptz,
 annullato_motivo text,
 check (num_nonnulls(ordine_riga_id, asporto_riga_id, voucher_id) = 1),
 check (pezzi is not null or esito='da_collegare'),
 check ((annullato_il is null) = (annullato_motivo is null)),
 unique nulls not distinct (voucher_id, prodotto_id, ordine_riga_id, asporto_riga_id)
);

create table public.banco_consumo_lotti (
 id bigint generated always as identity primary key,
 consumo_id uuid not null references public.banco_consumi(id),
 produzione_id bigint not null references public.produzioni(id),
 invio_id bigint references public.banco_invii(id),
 quantita numeric not null check (quantita > 0 and quantita = round(quantita,3)),
 unique nulls not distinct (consumo_id, produzione_id, invio_id)
);
create index banco_consumo_lotti_produzione on public.banco_consumo_lotti(produzione_id,invio_id);
create index banco_consumo_lotti_invio on public.banco_consumo_lotti(invio_id) where invio_id is not null;

alter table public.banco_consumi enable row level security;
alter table public.banco_consumo_lotti enable row level security;
create policy lettura_ammessi on public.banco_consumi for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.banco_consumo_lotti for select to authenticated using (public.ammesso());
grant select on public.banco_consumi, public.banco_consumo_lotti to authenticated;

create view privato.banco_lotti_in_vendita as
 select p.id as produzione, null::bigint as invio, p.ricetta_id, p.unita, p.data_produzione as data,
        p.data_produzione, p.scadenza, p.quantita
 from public.produzioni p where p.destinazione='banco' and p.stato='registrata'
 union all
 select p.id, i.id, p.ricetta_id, p.unita, i.data, p.data_produzione, p.scadenza, a.quantita
 from public.banco_invio_lotti a
 join public.banco_invii i on i.id=a.invio_id and i.annullato_il is null
 join public.produzioni p on p.id=a.produzione_id and p.stato='registrata';

create view privato.banco_lotti_vendibili as
 select l.*, l.quantita-coalesce((
   select sum(a.quantita) from public.banco_consumo_lotti a
   join public.banco_consumi c on c.id=a.consumo_id and c.annullato_il is null
   where a.produzione_id=l.produzione and a.invio_id is not distinct from l.invio
 ),0) as disponibile
 from privato.banco_lotti_in_vendita l
 where l.scadenza is null or l.scadenza>=l.data;

create function privato.banco_consuma_prodotto(
 p_menu bigint,p_asporto bigint,p_voucher uuid,p_prodotto bigint,p_nome text,p_pezzi integer,p_data date
) returns void language plpgsql set search_path = '' as $$
declare
 v_prodotto public.prodotti;
 v_canonico public.prodotti_nome_nostro;
 v_ricetta public.ricette;
 v_consumo uuid;
 v_resto numeric := p_pezzi;
 v_unita text := 'pz';
 v_preleva numeric;
 v_operatore text := coalesce(auth.jwt()->>'email',case when p_menu is null then 'Banco B&B' else 'Menu' end);
 v_origine text := case when p_menu is null then 'Consumo B&B' else 'Consegna Menu' end;
 v_esito text;
 v_risultato jsonb;
 l record;
begin
 select * into v_prodotto from public.prodotti where id=p_prodotto;
 select * into v_canonico from public.prodotti_nome_nostro where prodotto_id=p_prodotto;
 v_esito := case when v_prodotto.ricetta_id is not null then 'lotto_finito'
                when v_canonico.prodotto_id is not null then 'magazzino' else 'da_collegare' end;
 insert into public.banco_consumi(ordine_riga_id,asporto_riga_id,voucher_id,prodotto_id,nome,pezzi,esito,data,operatore)
 values(p_menu,p_asporto,p_voucher,p_prodotto,coalesce(v_prodotto.nome,p_nome,'Prodotto QR da identificare'),p_pezzi,v_esito,p_data,v_operatore)
 returning id into v_consumo;

 if v_esito='da_collegare' then return; end if;
 if v_esito='magazzino' then
   if not pg_try_advisory_xact_lock(hashtext('magazzino_'||v_canonico.nome_nostro_id::text)) then
     raise exception 'Scorta in aggiornamento per �%�. Riprova la consegna.',v_prodotto.nome;
   end if;
   v_risultato := public.magazzino_scarica_interna(v_canonico.nome_nostro_id,p_pezzi,'pezzi',v_origine,v_consumo,v_operatore);
   if v_risultato->>'esito'='giacenza_insufficiente' and v_canonico.grammi_pezzo is not null then
     v_risultato := public.magazzino_scarica_interna(v_canonico.nome_nostro_id,p_pezzi*v_canonico.grammi_pezzo,'massa',v_origine,v_consumo,v_operatore);
   end if;
   if v_risultato->>'esito' is distinct from 'scaricato'
      or not exists(select 1 from public.magazzino_movimenti where chiave=v_consumo and tipo='scarico') then
     raise exception 'Scorta insufficiente o unit� da documentare per �%� (% pezzi richiesti).',v_prodotto.nome,p_pezzi;
   end if;
   return;
 end if;

 select * into v_ricetta from public.ricette where id=v_prodotto.ricetta_id;
 if coalesce(v_ricetta.semilavorato,false) then raise exception '�%� � associato a una ricetta di semilavorato.',v_prodotto.nome; end if;
 if not pg_try_advisory_xact_lock(hashtext('banco_ricetta_'||v_ricetta.id::text)) then
   raise exception 'Banco in aggiornamento per �%�. Riprova la consegna.',v_prodotto.nome;
 end if;
 if coalesce((select sum(f.disponibile) from privato.banco_lotti_vendibili f
       where f.data=p_data and f.ricetta_id=v_ricetta.id and f.unita='pz' and f.disponibile>0),0)<p_pezzi
    and v_ricetta.peso_pezzo_g>0 and mod(p_pezzi*v_ricetta.peso_pezzo_g,1)=0
    and coalesce((select sum(f.disponibile) from privato.banco_lotti_vendibili f
       where f.data=p_data and f.ricetta_id=v_ricetta.id and f.unita='kg' and f.disponibile>0),0)>=p_pezzi*v_ricetta.peso_pezzo_g/1000 then
   v_unita := 'kg';
   v_resto := p_pezzi*v_ricetta.peso_pezzo_g/1000;
 end if;
 if exists(select 1 from public.banco_vendite where data=p_data and ricetta_id=v_ricetta.id and unita=v_unita) then
   raise exception 'Giornata gi� chiusa per �%� (%).',v_prodotto.nome,v_unita;
 end if;
 for l in select * from privato.banco_lotti_vendibili f
   where f.data=p_data and f.ricetta_id=v_ricetta.id and f.unita=v_unita and f.disponibile>0
   order by f.data_produzione,f.produzione,f.invio
 loop
   v_preleva := least(v_resto,l.disponibile);
   insert into public.banco_consumo_lotti(consumo_id,produzione_id,invio_id,quantita)
   values(v_consumo,l.produzione,l.invio,v_preleva);
   v_resto := v_resto-v_preleva;
   exit when v_resto=0;
 end loop;
 if v_resto>0 then
   raise exception 'Banco insufficiente per �%�: mancano % %. Invia prima i lotti in riserva o registra la produzione al banco.',v_prodotto.nome,v_resto,v_unita;
 end if;
end $$;

create function privato.banco_consumi_origine() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
 v_data date := (now() at time zone 'Europe/Rome')::date;
 r record;
begin
 case tg_table_name
 when 'menu_ordini' then
   for r in select * from public.menu_ordini_righe where ordine_id=new.id order by id loop
     if r.prodotto_id is null and r.nome='Coperto' then continue; end if;
     perform privato.banco_consuma_prodotto(r.id,null,null,r.prodotto_id,r.nome,r.quantita,v_data);
   end loop;
 when 'bb_asporto' then
   for r in select * from public.bb_asporto_righe where asporto_id=new.id and consegnata>0 order by id loop
     perform privato.banco_consuma_prodotto(null,r.id,null,r.prodotto_id,r.nome,r.consegnata,v_data);
   end loop;
 when 'bb_voucher' then
   if new.principale_id is null and new.bevanda_id is null then
     perform privato.banco_consuma_prodotto(null,null,new.id,null,new.scelta,null,v_data);
   else
     for r in select prodotto,count(*)::integer as pezzi
       from unnest(array[new.principale_id,new.bevanda_id]) as prodotti(prodotto)
       where prodotto is not null group by prodotto order by prodotto
     loop
       perform privato.banco_consuma_prodotto(null,null,new.id,r.prodotto,new.scelta,r.pezzi,v_data);
     end loop;
   end if;
 end case;
 return new;
end $$;

create trigger banco_consumi_menu after update of stato on public.menu_ordini for each row
 when (old.stato is distinct from new.stato and new.stato='completato') execute function privato.banco_consumi_origine();
create trigger banco_consumi_asporto after update of stato on public.bb_asporto for each row
 when (old.stato is distinct from new.stato and new.stato='consegnato') execute function privato.banco_consumi_origine();
create trigger banco_consumi_voucher after update of stato on public.bb_voucher for each row
 when (old.stato is distinct from new.stato and new.stato='usato') execute function privato.banco_consumi_origine();

create or replace function public.ordine_stato(p_id bigint,p_stato text,p_motivo text default null)
returns text language plpgsql security definer set search_path = '' as $$
declare
 o public.menu_ordini;
 v_storno boolean := p_stato='storna_consegna';
 v_nuovo text := case when v_storno then 'annullato' else p_stato end;
 v_operatore text := coalesce(auth.jwt()->>'email','sistema');
 r record;
begin
 if not coalesce(public.ammesso(),false) then raise exception 'accesso non consentito'; end if;
 select * into o from public.menu_ordini where id=p_id for update;
 if not found then raise exception 'ordine inesistente'; end if;
 if v_nuovo is null or v_nuovo not in ('in_corso','pronto','completato','annullato') then raise exception 'stato non valido'; end if;
 if o.stato=v_nuovo then return o.stato; end if;
 if not ((not v_storno and o.stato='nuovo')
     or (not v_storno and o.stato='in_corso' and v_nuovo in ('pronto','completato','annullato'))
     or (not v_storno and o.stato='pronto' and v_nuovo in ('completato','annullato'))
     or (v_storno and o.stato='completato')) then
   raise exception 'da �%� non si passa a �%�',o.stato,p_stato;
 end if;
 if v_nuovo='annullato' and nullif(btrim(p_motivo),'') is null then raise exception 'serve il motivo dell''annullamento'; end if;
 if v_storno then
   if not exists(select 1 from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id where m.ordine_id=p_id) then
     raise exception 'La consegna precedente non ha movimenti di scorta da stornare.';
   end if;
   for r in select distinct p.ricetta_id,p.unita,c.data from public.banco_consumi c
       join public.menu_ordini_righe m on m.id=c.ordine_riga_id
       join public.banco_consumo_lotti l on l.consumo_id=c.id join public.produzioni p on p.id=l.produzione_id
       where m.ordine_id=p_id and c.annullato_il is null order by p.ricetta_id,p.unita,c.data
   loop
     if not pg_try_advisory_xact_lock(hashtext('banco_ricetta_'||r.ricetta_id::text)) then raise exception 'Banco in aggiornamento. Riprova lo storno.'; end if;
     if exists(select 1 from public.banco_vendite where data=r.data and ricetta_id=r.ricetta_id and unita=r.unita) then
       raise exception 'Giornata banco gi� chiusa. La chiusura va verificata prima di ripristinare i lotti.';
     end if;
   end loop;
   for r in select distinct mm.riga_id,ml.nome_nostro_id
     from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
     join public.magazzino_movimenti mm on mm.chiave=c.id and mm.tipo='scarico'
     left join public.magazzino_lotti ml on ml.riga_id=mm.riga_id
     where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null
     order by mm.riga_id,ml.nome_nostro_id
   loop
     if r.nome_nostro_id is not null and not pg_try_advisory_xact_lock(hashtext('magazzino_'||r.nome_nostro_id::text)) then
       raise exception 'Scorta in aggiornamento. Riprova lo storno.';
     end if;
     if not pg_try_advisory_xact_lock(hashtextextended('magazzino_riga/'||r.riga_id::text,0)) then
       raise exception 'Conta fisica in corso. Riprova lo storno.';
     end if;
   end loop;
   if exists(select 1 from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
       join public.magazzino_movimenti mm on mm.chiave=c.id and mm.tipo='scarico'
       join public.magazzino_conteggi f on f.riga_id=mm.riga_id and f.contato_il>=mm.creato_il
       where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null) then
     raise exception 'Scorta gi� ricontata dopo la consegna. Verifica prima la conta fisica per evitare un doppio rientro.';
   end if;
   insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore)
   select mm.riga_id,'storno',mm.quantita,mm.unita,'manuale','Storno consegna Menu',c.id,v_operatore
   from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
   join public.magazzino_movimenti mm on mm.chiave=c.id and mm.tipo='scarico'
   where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null;
   update public.banco_consumi c set annullato_il=now(),annullato_motivo=btrim(p_motivo)
   from public.menu_ordini_righe m where m.id=c.ordine_riga_id and m.ordine_id=p_id and c.annullato_il is null;
 end if;
 update public.menu_ordini set stato=v_nuovo,annullato_motivo=case when v_nuovo='annullato' then btrim(p_motivo) end,aggiornato_il=now() where id=p_id;
 insert into public.menu_ordini_storico(ordine_id,da,a,motivo,utente) values(p_id,o.stato,v_nuovo,nullif(btrim(p_motivo),''),v_operatore);
 return v_nuovo;
end $$;

create function privato.banco_proteggi_consumo() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_ricetta uuid;
begin
 v_ricetta := old.ricetta_id;
 if not pg_try_advisory_xact_lock(hashtext('banco_ricetta_'||v_ricetta::text)) then raise exception 'Consegna al banco in corso. Riprova.'; end if;
 if exists(select 1 from public.banco_consumo_lotti l join public.banco_consumi c on c.id=l.consumo_id
   where c.annullato_il is null and case when tg_table_name='produzioni' then l.produzione_id=old.id else l.invio_id=old.id end) then
   raise exception 'Lotto gi� utilizzato in una consegna. Verifica prima i consumi collegati.';
 end if;
 return new;
end $$;

create trigger banco_produzione_consumata before update on public.produzioni for each row
 when ((old.ricetta_id,old.unita,old.quantita,old.data_produzione,old.destinazione,old.stato,old.scadenza,old.lotto_codice)
      is distinct from (new.ricetta_id,new.unita,new.quantita,new.data_produzione,new.destinazione,new.stato,new.scadenza,new.lotto_codice))
 execute function privato.banco_proteggi_consumo();
create trigger banco_invio_consumato before update of annullato_il on public.banco_invii for each row
 when (old.annullato_il is null and new.annullato_il is not null) execute function privato.banco_proteggi_consumo();

create view public.banco_vendite_registrate with (security_invoker=true) as
 select c.data,p.ricetta_id,p.unita,sum(l.quantita) as consegnati
 from public.banco_consumi c join public.banco_consumo_lotti l on l.consumo_id=c.id
 join public.produzioni p on p.id=l.produzione_id
 where c.annullato_il is null group by c.data,p.ricetta_id,p.unita;
grant select on public.banco_vendite_registrate to authenticated;

create function privato.banco_chiusura_verifica_consumi() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_consegnati numeric;
begin
 select consegnati into v_consegnati from public.banco_vendite_registrate
 where data=new.data and ricetta_id=new.ricetta_id and unita=new.unita;
 if new.venduti<coalesce(v_consegnati,0) then
   raise exception 'Sono gi� state registrate consegne per % %. Il totale venduto non pu� essere inferiore.',v_consegnati,new.unita;
 end if;
 return new;
end $$;
create trigger banco_chiusura_consumi before insert or update on public.banco_vendite for each row
 execute function privato.banco_chiusura_verifica_consumi();

insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,tabelle,viste,pagine,associazione) values
 ('banco_consumi_consegne','Magazzino','Prodotti effettivamente consegnati e relativi storni','Ordini Menu, QR e ritiri B&B',
  'Conferma consegna, quantit� ritirata o lettura QR usato','banco_consumi, banco_consumo_lotti, magazzino_movimenti',
  'banco_vendite_registrate','Menu  Ordini del locale, B&B  Ordini del giorno, Lotti  Banco e vendite',
  'Chiavi delle righe di origine; FIFO sui lotti finiti inviati al banco o del nome canonico per prodotti diretti')
on conflict (chiave) do nothing;

CREATE OR REPLACE FUNCTION public.bb_asporto_consegna(p_codice text, p_consegnate jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a public.bb_asporto%rowtype; r public.bb_asporto_righe%rowtype; v_q integer; v_add numeric := 0; v_saldo_prima numeric; v_diff numeric; v_cod text := upper(btrim(regexp_replace(coalesce(p_codice, ''), '^BBA:', '', 'i')));
  v_x jsonb; v_da_collegare integer;
begin
  select * into a from public.bb_asporto where codice = v_cod for update;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  if a.stato <> 'ordinato' then return jsonb_build_object('esito', a.stato); end if;
  if p_consegnate is not null then
    if jsonb_typeof(p_consegnate) <> 'array' then raise exception 'elenco quantit� consegnate non valido'; end if;
    if exists (
      select 1 from jsonb_array_elements(p_consegnate) x
      left join public.bb_asporto_righe rr on rr.id=(x->>'riga_id')::bigint and rr.asporto_id=a.id
      where rr.id is null
    ) or exists (
      select 1 from jsonb_array_elements(p_consegnate) x group by (x->>'riga_id')::bigint having count(*)>1
    ) then raise exception 'righe consegnate inesistenti o duplicate'; end if;
  end if;
  select coalesce(sum(importo), 0) into v_saldo_prima from public.bb_movimenti_wallet where struttura_id = a.struttura_id;
  for r in select * from public.bb_asporto_righe where asporto_id = a.id order by id loop
    v_q := r.quantita;
    if p_consegnate is not null then
      select x into v_x from jsonb_array_elements(p_consegnate) x where (x->>'riga_id')::bigint = r.id limit 1;
      if v_x is not null then
        v_q := (v_x->>'quantita')::integer;
        if v_q is null or v_q < 0 or v_q > r.quantita then raise exception 'quantit� consegnata non valida per %', r.nome; end if;
      end if;
    end if;
    update public.bb_asporto_righe set consegnata = v_q where id = r.id;
    v_add := v_add + v_q * r.prezzo;
  end loop;
  update public.bb_asporto set stato = 'consegnato', addebitato = v_add, consegnato_il = now() where id = a.id;
  if v_add > 0 then insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, asporto_id) values (a.struttura_id, 'consumo', -v_add, a.id); end if;
  v_diff := a.impegnato - v_add;
  if v_diff > 0 then
    insert into public.bb_notifiche (struttura_id, testo) values (a.struttura_id,
      format('Ritiro parziale dell''ordine asporto del %s: addebitati %s euro su %s impegnati. Tornano %s euro nel tuo credito (saldo prima %s euro, dopo %s euro).',
             to_char(a.giorno, 'DD/MM/YYYY'), v_add, a.impegnato, v_diff, v_saldo_prima, v_saldo_prima - v_add));
  end if;
  select count(*) into v_da_collegare from public.banco_consumi c join public.bb_asporto_righe ar on ar.id=c.asporto_riga_id
  where ar.asporto_id=a.id and c.esito='da_collegare';
  return jsonb_build_object('esito', 'consegnato', 'addebitato', v_add, 'impegnato', a.impegnato,
    'tornano', greatest(v_diff, 0), 'scorte_da_collegare', v_da_collegare);
end $function$;

CREATE OR REPLACE FUNCTION public.bb_voucher_consuma(p_codice text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v public.bb_voucher%rowtype; v_da_collegare integer;
begin
  select * into v from public.bb_voucher where codice = upper(btrim(p_codice)) for update;
  if not found then return jsonb_build_object('esito', 'sconosciuto'); end if;
  if v.stato <> 'valido' then return jsonb_build_object('esito', v.stato, 'camera', v.camera, 'scelta', v.scelta, 'servizio', v.servizio); end if;
  update public.bb_voucher set stato = 'usato', usato_il = now() where id = v.id;
  insert into public.bb_movimenti_wallet (struttura_id, tipo, importo, voucher_id) values (v.struttura_id, 'consumo', -(v.importo + v.supplemento), v.id);
  select count(*) into v_da_collegare from public.banco_consumi where voucher_id=v.id and esito='da_collegare';
  return jsonb_build_object('esito', 'consumato', 'camera', v.camera, 'importo', v.importo, 'supplemento', v.supplemento,
    'servizio', v.servizio, 'scelta', v.scelta, 'scorte_da_collegare', v_da_collegare);
end $function$;

