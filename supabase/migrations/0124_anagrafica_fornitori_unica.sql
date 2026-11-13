-- Anagrafica fornitori UNICA (richiesta del titolare 13/11/2026): la tabella fornitori_anagrafica (l'anagrafica inserita dal titolare) è l'unica fonte
-- per Fatture, Banca, Pagamenti e Lotti. Ogni fattura ricevuta con un fornitore nuovo crea la sua scheda (origine «fattura») e il suo posto in Lotti;
-- i dati mancanti (email, PEC, telefono, agente, email agente, email per gli ordini, modalità di pagamento) si chiedono al titolare dalla pagina Fornitori.
--  • «Merce» o «non merce» per Lotti derivano da escluso_magazzino dell'anagrafica; una decisione presa in Lotti aggiorna la stessa scheda (e viceversa).
--  • Mai sovrascrivere un dato già scritto dal titolare. Nessuna cancellazione. Un campo «non c'è / non serve» si segna a parte (non_applicabile).
--  • La vecchia tabella anagrafica_fornitori (0028) resta ma non è più letta: i lettori usano questa.

alter table public.fornitori_anagrafica
  add column if not exists soggetto_id     uuid references public.soggetti (id),
  add column if not exists pec             text,
  add column if not exists agente_nome     text,
  add column if not exists agente_telefono text,
  add column if not exists agente_email    text,
  add column if not exists email_ordini    text,
  add column if not exists non_applicabile text[] not null default '{}',
  add column if not exists origine         text not null default 'anagrafica' check (origine in ('anagrafica','fattura','manuale','storico')),
  add column if not exists aggiornato_il   timestamptz,
  add column if not exists aggiornato_da   text;
create unique index if not exists fornitori_anagrafica_soggetto on public.fornitori_anagrafica (soggetto_id) where soggetto_id is not null;

-- Aggancio delle schede già presenti ai soggetti delle fatture: per partita IVA / codice fiscale / chiave.
update public.fornitori_anagrafica a set soggetto_id = m.sid
from (
  select distinct on (p.chiave) p.chiave, p.sid
  from (
    select distinct on (s.id) a2.chiave, s.id as sid
    from public.fornitori_anagrafica a2
    join public.soggetti s on s.partita_iva = a2.partita_iva or s.codice_fiscale = a2.codice_fiscale or a2.chiave = s.partita_iva or a2.chiave = public.chiave_nome(s.denominazione)
    where a2.soggetto_id is null
    order by s.id, a2.chiave
  ) p
  order by p.chiave, p.sid
) m
where a.chiave = m.chiave and a.soggetto_id is null;

-- Il motore: assicura scheda e posto in Lotti per un soggetto.
create or replace function public.fornitore_assicura(p_soggetto uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.soggetti; a public.fornitori_anagrafica; v_ultima date; v_chiave text; v_stato text;
begin
  select * into s from public.soggetti where id = p_soggetto;
  if not found then return; end if;
  select * into a from public.fornitori_anagrafica where soggetto_id = p_soggetto;
  if not found then
    select * into a from public.fornitori_anagrafica
     where soggetto_id is null and (partita_iva = s.partita_iva or codice_fiscale = s.codice_fiscale or chiave = s.partita_iva or chiave = public.chiave_nome(s.denominazione))
     order by chiave limit 1;
    if found then
      update public.fornitori_anagrafica set soggetto_id = p_soggetto where chiave = a.chiave returning * into a;
    else
      select max(f.data) into v_ultima from public.fatture f where f.soggetto_id = p_soggetto and f.verso = 'ricevuta';
      v_chiave := coalesce(nullif(s.partita_iva, ''), nullif(s.codice_fiscale, ''), public.chiave_nome(s.denominazione));
      insert into public.fornitori_anagrafica (chiave, nome, partita_iva, codice_fiscale, soggetto_id, origine, fonte)
      values (v_chiave, s.denominazione, nullif(s.partita_iva, ''), nullif(s.codice_fiscale, ''), p_soggetto,
              case when coalesce(v_ultima, current_date) >= date '2026-01-01' then 'fattura' else 'storico' end, 'creata da una fattura ricevuta')
      on conflict (chiave) do update set soggetto_id = coalesce(public.fornitori_anagrafica.soggetto_id, excluded.soggetto_id)
      returning * into a;
    end if;
  end if;
  -- posto in Lotti: stato derivato dall'anagrafica solo se nessuno l'ha deciso in Lotti
  insert into public.lotti_fornitori (soggetto_id) values (p_soggetto) on conflict do nothing;
  v_stato := case when a.escluso_magazzino is true then 'non_merce' when a.escluso_magazzino is false then 'merce' else 'da_decidere' end;
  update public.lotti_fornitori set stato = v_stato, deciso_il = now(), deciso_da = 'anagrafica fornitori'
   where soggetto_id = p_soggetto and stato = 'da_decidere' and deciso_da is null and v_stato <> 'da_decidere';
end $$;
revoke all on function public.fornitore_assicura(uuid) from public, anon, authenticated;

create or replace function public.trg_fattura_fornitore() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.verso = 'ricevuta' and new.soggetto_id is not null then perform public.fornitore_assicura(new.soggetto_id); end if;
  return new;
end $$;
revoke all on function public.trg_fattura_fornitore() from public, anon, authenticated;
drop trigger if exists fatture_fornitore on public.fatture;
create trigger fatture_fornitore after insert on public.fatture for each row execute function public.trg_fattura_fornitore();

-- Il titolare salva la scheda (una sola funzione per Fornitori e Lotti).
create or replace function public.fornitore_salva(p_soggetto uuid, p_campi jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare k text; v_na text[];
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  perform public.fornitore_assicura(p_soggetto);
  foreach k in array array['email','pec','agente_email','email_ordini'] loop
    if p_campi ? k and nullif(btrim(p_campi->>k), '') is not null and (p_campi->>k) !~ '^[^\s@,;]+@[^\s@,;]+\.[^\s@,;]+$' then
      raise exception 'indirizzo non valido (%): scrivi un solo indirizzo email', k;
    end if;
  end loop;
  if p_campi ? 'metodo' and nullif(p_campi->>'metodo', '') is not null and (p_campi->>'metodo') not in ('cassa','banca','misto','non si paga') then
    raise exception 'modalità di pagamento non valida';
  end if;
  if p_campi ? 'non_applicabile' then
    select coalesce(array_agg(x), '{}') into v_na from jsonb_array_elements_text(p_campi->'non_applicabile') x
     where x in ('email','pec','telefono','agente','email_agente','email_ordini');
  end if;
  update public.fornitori_anagrafica set
    email = case when p_campi ? 'email' then nullif(btrim(p_campi->>'email'), '') else email end,
    pec = case when p_campi ? 'pec' then nullif(btrim(p_campi->>'pec'), '') else pec end,
    telefono = case when p_campi ? 'telefono' then nullif(btrim(p_campi->>'telefono'), '') else telefono end,
    agente_nome = case when p_campi ? 'agente_nome' then nullif(btrim(p_campi->>'agente_nome'), '') else agente_nome end,
    agente_telefono = case when p_campi ? 'agente_telefono' then nullif(btrim(p_campi->>'agente_telefono'), '') else agente_telefono end,
    agente_email = case when p_campi ? 'agente_email' then nullif(btrim(p_campi->>'agente_email'), '') else agente_email end,
    email_ordini = case when p_campi ? 'email_ordini' then nullif(btrim(p_campi->>'email_ordini'), '') else email_ordini end,
    iban = case when p_campi ? 'iban' then nullif(upper(replace(p_campi->>'iban', ' ', '')), '') else iban end,
    metodo = case when p_campi ? 'metodo' then nullif(p_campi->>'metodo', '') else metodo end,
    cessato = case when p_campi ? 'cessato' then (p_campi->>'cessato')::boolean else cessato end,
    escluso_magazzino = case when p_campi ? 'escluso_magazzino' then (p_campi->>'escluso_magazzino')::boolean else escluso_magazzino end,
    non_applicabile = case when p_campi ? 'non_applicabile' then v_na else non_applicabile end,
    aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email'
  where soggetto_id = p_soggetto;
  if p_campi ? 'escluso_magazzino' then
    update public.lotti_fornitori set
      stato = case when (p_campi->>'escluso_magazzino') = 'true' then 'non_merce' when (p_campi->>'escluso_magazzino') = 'false' then 'merce' else 'da_decidere' end,
      deciso_il = now(), deciso_da = auth.jwt()->>'email'
    where soggetto_id = p_soggetto;
  end if;
end $$;
revoke all on function public.fornitore_salva(uuid, jsonb) from public, anon;
grant execute on function public.fornitore_salva(uuid, jsonb) to authenticated;

-- La decisione presa in Lotti (Merce / Non è merce / Da decidere) aggiorna la stessa scheda.
create or replace function public.lotti_segna_fornitore(p_soggetto uuid, p_stato text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_stato not in ('da_decidere', 'merce', 'non_merce') then raise exception 'stato non valido'; end if;
  perform public.fornitore_assicura(p_soggetto);
  update public.lotti_fornitori set stato = p_stato, deciso_il = now(), deciso_da = auth.jwt()->>'email' where soggetto_id = p_soggetto;
  update public.fornitori_anagrafica set escluso_magazzino = case p_stato when 'merce' then false when 'non_merce' then true else null end,
         aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email'
   where soggetto_id = p_soggetto;
end $$;

-- Scheda unica per le pagine: dati, stato per Lotti, ultima fattura e dati mancanti.
create or replace view public.fornitori_scheda with (security_invoker = true) as
select a.soggetto_id, a.chiave, s.denominazione, a.partita_iva, a.codice_fiscale, a.email, a.pec, a.telefono, a.agente_nome, a.agente_telefono, a.agente_email,
       a.email_ordini, a.iban, a.metodo, a.escluso_magazzino, coalesce(a.cessato, false) as cessato, a.non_applicabile, a.origine, a.aggiornato_il,
       lf.stato as lotti_stato,
       (select max(f.data) from public.fatture f where f.soggetto_id = a.soggetto_id and f.verso = 'ricevuta') as ultima_fattura,
       (select count(*) from public.fatture f where f.soggetto_id = a.soggetto_id and f.verso = 'ricevuta') as n_fatture,
       array_remove(array[
         case when nullif(btrim(coalesce(a.email, '')), '') is null and not ('email' = any (a.non_applicabile)) then 'email' end,
         case when nullif(btrim(coalesce(a.pec, '')), '') is null and not ('pec' = any (a.non_applicabile)) then 'PEC' end,
         case when nullif(btrim(coalesce(a.telefono, '')), '') is null and not ('telefono' = any (a.non_applicabile)) then 'telefono' end,
         case when nullif(btrim(coalesce(a.agente_nome, '')), '') is null and not ('agente' = any (a.non_applicabile)) then 'agente' end,
         case when nullif(btrim(coalesce(a.agente_email, '')), '') is null and not ('email_agente' = any (a.non_applicabile)) and not ('agente' = any (a.non_applicabile)) then 'email agente' end,
         case when nullif(btrim(coalesce(a.email_ordini, '')), '') is null and not ('email_ordini' = any (a.non_applicabile)) then 'email per gli ordini' end,
         case when a.metodo is null then 'modalità di pagamento' end
       ], null) as mancanti
from public.fornitori_anagrafica a
join public.soggetti s on s.id = a.soggetto_id
left join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id;
revoke all on public.fornitori_scheda from anon;
grant select on public.fornitori_scheda to authenticated;

-- I lettori della banca e degli assegni usano l'anagrafica unica.
create or replace function public.banca_candidati(p_movimento bigint)
returns table (fattura_id uuid, numero text, data date, importo numeric, numero_in_causale boolean, nome_in_causale boolean)
language sql stable security definer set search_path = '' as $$
  select f.id, f.numero, f.data, coalesce(f.netto_da_pagare, f.totale),
         upper(m.descrizione) ~ ('(^|[^A-Z0-9])' || regexp_replace(upper(f.numero), '([^A-Z0-9])', '\\\1', 'g') || '([^A-Z0-9]|$)')
           and length(f.numero) >= 4,
         exists (
           select 1 from public.soggetti s,
             lateral (
               select w from regexp_split_to_table(upper(regexp_replace(s.denominazione, '[^A-Za-z0-9]+', ' ', 'g')), ' ') w
               where length(w) >= 4 and w ~ '[A-Z]'
                 and w not in ('SRLS', 'SRL', 'SPA', 'SNC', 'SAS', 'SOCIETA', 'ITALIA', 'DITTA', 'BRANCH')
               limit 1
             ) k
           where s.id = f.soggetto_id
             and upper(m.descrizione) ~ ('(^|[^A-Z0-9])' || k.w || '([^A-Z0-9]|$)')
         )
  from public.movimenti_banca m
  join public.fatture f
    on f.data >= date '2026-01-01'
   and f.verso = case when m.importo < 0 then 'ricevuta' else 'emessa' end
   and abs(coalesce(f.netto_da_pagare, f.totale)) = abs(m.importo)
   and f.data <= m.data_contabile
  where m.id = p_movimento
    and m.data_contabile >= date '2026-01-01'
    and ((select auth.uid()) is null or (select public.ammesso()))
    and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null)
    and not exists (
      select 1 from public.fornitori_anagrafica a
       where a.soggetto_id = f.soggetto_id
         and (a.metodo = 'non si paga' or (f.verso = 'ricevuta' and a.metodo = 'cassa'))
    )
$$;

-- Riempimento iniziale: ogni fornitore con fatture ha scheda e posto in Lotti; le decisioni dell'anagrafica passano a Lotti.
do $$
declare r record;
begin
  for r in select distinct soggetto_id from public.fatture where verso = 'ricevuta' and soggetto_id is not null loop
    perform public.fornitore_assicura(r.soggetto_id);
  end loop;
end $$;
