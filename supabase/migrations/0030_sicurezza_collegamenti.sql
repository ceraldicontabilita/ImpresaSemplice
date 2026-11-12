-- Correzioni dall'audit Supabase (12/11/2026) sulle funzioni della 0028 e indici della 0029.
revoke execute on function public.banca_controlla_quote() from public, anon, authenticated;
revoke execute on function public.trg_fatture_banca_ricontrolla() from public, anon, authenticated;

-- Candidati: un utente registrato ma non ammesso non deve leggere i movimenti.
-- Il controllo vale solo quando c'è un utente collegato (auth.uid() non nullo): il trigger non ne ha.
create or replace function public.banca_candidati(p_movimento bigint)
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
    and ((select auth.uid()) is null or (select public.ammesso()))
    and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null)
    and not exists (
      select 1 from public.anagrafica_fornitori a
       where a.soggetto_id = f.soggetto_id
         and (a.metodo_pagamento = 'non si paga' or (f.verso = 'ricevuta' and a.metodo_pagamento = 'Cassa'))
    )
$$;

create index if not exists lotti_soggetto_idx on public.lotti(soggetto_id);
create index if not exists lotti_fattura_idx on public.lotti(fattura_id);
