-- Passo 4: aggancio tra movimenti bancari e fatture (2026).
-- Regole: contabilità dal 2026 (solo movimenti e fatture con data 2026); nulla viene cancellato
-- (uno scollegamento marca la riga come annullata); registrazioni alla data del fatto.
--
-- Tre esiti per ogni movimento senza collegamento:
-- 1. automatico: un solo candidato, numero fattura nella causale come parola intera, importo esatto al centesimo;
-- 2. titolare: più candidati, o solo importo uguale. Il sistema non sceglie: lo decide il titolare
--    con banca_collega(movimento, fattura);
-- 3. aspetta: nessun candidato. Resta in «Da collegare».
-- Il sistema ricontrolla le righe aperte a ogni fattura nuova (trigger su fatture).

create table public.banca_collegamenti (
  id bigint generated always as identity primary key,
  movimento_id bigint not null references public.movimenti_banca(id) on delete restrict,
  fattura_id uuid not null references public.fatture(id) on delete restrict,
  importo numeric(14,2) not null check (importo > 0),
  esito text not null check (esito in ('automatico', 'titolare')),
  motivo text not null check (btrim(motivo) <> ''),
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);
-- Finché non esistono pagamenti cumulativi: un movimento ha al più un collegamento attivo,
-- e una fattura al più un pagamento attivo.
create unique index banca_collegamenti_movimento_attivo on public.banca_collegamenti(movimento_id) where annullato_il is null;
create unique index banca_collegamenti_fattura_attiva on public.banca_collegamenti(fattura_id) where annullato_il is null;

alter table public.banca_collegamenti enable row level security;
create policy lettura_ammessi on public.banca_collegamenti for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.banca_collegamenti from anon, authenticated;

-- Candidati per un movimento: fatture del verso giusto (uscita = fattura ricevuta, entrata = emessa),
-- dell'anno 2026, con importo esatto (netto da pagare o totale) e data della fattura non successiva al movimento.
-- Due segni, ognuno come parola intera nella causale:
-- numero_in_causale = il numero della fattura (almeno 4 caratteri);
-- nome_in_causale = la prima parola significativa della denominazione del fornitore (es. ENEL da «Enel Energia S.p.A.»).
create function public.banca_candidati(p_movimento bigint)
returns table (fattura_id uuid, numero text, data date, importo numeric, numero_in_causale boolean, nome_in_causale boolean)
language sql stable security definer set search_path = ''
as $$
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
    and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null)
$$;
revoke execute on function public.banca_candidati(bigint) from public, anon;
grant execute on function public.banca_candidati(bigint) to authenticated;

-- Aggancio automatico: solo il caso sicuro. Ritorna quanti movimenti ha agganciato.
create function public.banca_aggancia_automatici()
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  n integer := 0;
begin
  with candidati as (
    select m.id as movimento_id, x.fattura_id, abs(m.importo) as importo, x.numero_in_causale, x.nome_in_causale,
           count(*) filter (where x.numero_in_causale or x.nome_in_causale) over (partition by m.id) as n_segni
    from public.movimenti_banca m
    cross join lateral public.banca_candidati(m.id) x
    where m.data_contabile >= date '2026-01-01'
      and not exists (select 1 from public.banca_collegamenti b where b.movimento_id = m.id and b.annullato_il is null)
  ), sicuri as (
    select movimento_id, fattura_id, importo,
           case when numero_in_causale then 'numero fattura nella causale'
                else 'nome del fornitore nella causale' end as segno
    from candidati
    where n_segni = 1 and (numero_in_causale or nome_in_causale)
      and not exists (select 1 from public.banca_collegamenti b where b.fattura_id = candidati.fattura_id and b.annullato_il is null)
  ), inseriti as (
    insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
    select movimento_id, fattura_id, importo, 'automatico',
           'Importo esatto al centesimo, unico candidato con segno: ' || segno
    from sicuri
    on conflict do nothing
    returning 1
  )
  select count(*) into n from inseriti;
  return n;
end;
$$;
revoke execute on function public.banca_aggancia_automatici() from public, anon, authenticated;

-- Ogni fattura nuova ricontrolla le righe aperte.
create function public.trg_fatture_banca_ricontrolla()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.data >= date '2026-01-01' then
    perform public.banca_aggancia_automatici();
  end if;
  return null;
end;
$$;
create trigger fatture_banca_ricontrolla after insert on public.fatture
  for each row execute function public.trg_fatture_banca_ricontrolla();

-- Il titolare sceglie il candidato (movimento, fattura). Il motivo è obbligatorio.
create function public.banca_collega(p_movimento bigint, p_fattura uuid, p_motivo text)
returns bigint
language plpgsql security definer set search_path = ''
as $$
declare
  nuovo bigint;
begin
  if not (select public.ammesso()) then
    raise exception 'Accesso non ammesso';
  end if;
  if btrim(coalesce(p_motivo, '')) = '' then
    raise exception 'Scrivi il motivo del collegamento';
  end if;
  if not exists (select 1 from public.banca_candidati(p_movimento) x where x.fattura_id = p_fattura) then
    raise exception 'La fattura non è un candidato di questo movimento (importo, verso o data non coincidono)';
  end if;
  insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
  select p_movimento, p_fattura, abs(m.importo), 'titolare', btrim(p_motivo)
  from public.movimenti_banca m where m.id = p_movimento
  returning id into nuovo;
  return nuovo;
end;
$$;
revoke execute on function public.banca_collega(bigint, uuid, text) from public, anon;
grant execute on function public.banca_collega(bigint, uuid, text) to authenticated;

-- Scollegamento: niente cancellazione, la riga resta con il motivo.
create function public.banca_scollega(p_collegamento bigint, p_motivo text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not (select public.ammesso()) then
    raise exception 'Accesso non ammesso';
  end if;
  if btrim(coalesce(p_motivo, '')) = '' then
    raise exception 'Scrivi il motivo dello scollegamento';
  end if;
  update public.banca_collegamenti
     set annullato_il = now(), annullato_motivo = btrim(p_motivo)
   where id = p_collegamento and annullato_il is null;
end;
$$;
revoke execute on function public.banca_scollega(bigint, text) from public, anon;
grant execute on function public.banca_scollega(bigint, text) to authenticated;

-- Da collegare: movimenti 2026 senza collegamento attivo, con quanti candidati hanno.
create view public.banca_da_collegare with (security_invoker = true) as
select m.id as movimento_id, m.data_contabile, m.importo, m.descrizione, m.conto_id,
       (select count(*) from public.banca_candidati(m.id)) as candidati
from public.movimenti_banca m
where m.data_contabile >= date '2026-01-01'
  and not exists (select 1 from public.banca_collegamenti c where c.movimento_id = m.id and c.annullato_il is null);
