-- 0560 · Assegni: gruppi e somme (livelli 2-4 del vecchio matcher)
--
-- Stato: APPLICATA il 21/11/2026 (sole creazioni di funzioni, nessun dato scritto).
-- Verifica: 0 proposte sui dati reali (0 assegni non collegati con fornitore).
-- Non è ancora collegata a nessun automatismo: va chiamata a mano o agganciata
-- all'import della banca (da decidere).
--
-- Regole (come il vecchio, assegni_auto_match.py):
--  - un fornitore alla volta (assegni.soggetto_id = fatture.soggetto_id);
--  - solo fatture passive (verso = 'ricevuta'), non note di credito;
--  - solo assegni dal 2026, non ancora collegati, con movimento in banca;
--  - finestra di 150 giorni tra assegno e fattura;
--  - si propone solo se la combinazione è UNICA (il matcher è conservativo):
--    più combinazioni valide = ambiguo, non si propone nulla;
--  - pool massimo 10 elementi per gruppo (oltre: non si cerca, per non
--    sbagliare e per tenere la ricerca veloce);
--  - tolleranza di 0,005 € per ogni elemento combinato.
--
-- Due livelli:
--  - 'assegni_una_fattura' (livelli 2 e 3): da 2 a 4 assegni, anche di importi
--    diversi o uguali, la cui somma è la fattura;
--  - 'una_fattura_piu_fatture' (livello 4): un assegno = da 2 a 4 fatture
--    dello stesso fornitore, la cui somma è l'importo dell'assegno.
--
-- Funzioni:
--  - assegni_gruppi_proposte(): SOLA LETTURA, restituisce le proposte;
--  - assegni_gruppi_applica(): scrive in banca_collegamenti solo le proposte
--    (esito 'automatico', motivo spiegato). Non cancella mai nulla.

create or replace function public.assegni_gruppi_proposte()
returns table(livello text, movimento_ids bigint[], fattura_ids uuid[], importo numeric)
language plpgsql
security definer
set search_path = ''
as $$
declare r record;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato';
  end if;

  -- LIVELLI 2 e 3: una fattura = somma di 2-4 assegni dello stesso fornitore
  for r in
    select f.id as fid, f.soggetto_id as sog, f.data as dat, coalesce(f.netto_da_pagare, f.totale) as imp
    from public.fatture f
    where f.verso = 'ricevuta' and not coalesce(f.nota_credito, false)
      and f.soggetto_id is not null and f.data >= date '2025-01-01'
      and not exists (select 1 from public.banca_collegamenti k
                      where k.fattura_id = f.id and k.annullato_il is null)
  loop
    return query
    with p as (
      select b.movimento_id as mid, b.importo as imp_a,
             row_number() over (order by b.data, b.movimento_id) as rn
      from public.assegni_banca b
      join public.assegni a on a.id = b.assegno_id
      where a.soggetto_id = r.sog
        and b.data between r.dat - 30 and r.dat + 150
        and b.data >= date '2026-01-01'
        and coalesce(b.collegato, 0) = 0
        and not exists (select 1 from public.banca_collegamenti k
                        where k.movimento_id = b.movimento_id and k.annullato_il is null)
    ),
    combo as (
      select array[a.rn, b.rn] as idx, a.imp_a + b.imp_a as tot
      from p a join p b on b.rn > a.rn
      where (select count(*) from p) <= 10
      union all
      select array[a.rn, b.rn, c2.rn], a.imp_a + b.imp_a + c2.imp_a
      from p a join p b on b.rn > a.rn join p c2 on c2.rn > b.rn
      where (select count(*) from p) <= 10
      union all
      select array[a.rn, b.rn, c2.rn, d.rn], a.imp_a + b.imp_a + c2.imp_a + d.imp_a
      from p a join p b on b.rn > a.rn join p c2 on c2.rn > b.rn join p d on d.rn > c2.rn
      where (select count(*) from p) <= 10
    ),
    ok as (
      select idx from combo
      where abs(tot - r.imp) <= 0.005 * array_length(idx, 1)
    ),
    uno as (
      select idx from ok where (select count(*) from ok) = 1
    )
    select 'assegni_una_fattura'::text,
           (select array_agg(p.mid order by p.rn) from p, uno u where p.rn = any(u.idx)),
           array[r.fid],
           r.imp
    from uno;
  end loop;

  -- LIVELLO 4: un assegno = 2-4 fatture dello stesso fornitore
  for r in
    select b.movimento_id as mid, b.importo as imp, b.data as dat, a.soggetto_id as sog
    from public.assegni_banca b
    join public.assegni a on a.id = b.assegno_id
    where a.soggetto_id is not null
      and b.data >= date '2026-01-01'
      and coalesce(b.collegato, 0) = 0
      and not exists (select 1 from public.banca_collegamenti k
                      where k.movimento_id = b.movimento_id and k.annullato_il is null)
  loop
    return query
    with f as (
      select x.id as fid, coalesce(x.netto_da_pagare, x.totale) as imp_f,
             row_number() over (order by x.data, x.id) as rn
      from public.fatture x
      where x.verso = 'ricevuta' and not coalesce(x.nota_credito, false)
        and x.soggetto_id = r.sog
        and x.data between r.dat - 150 and r.dat + 30
        and x.data >= date '2025-01-01'
        and not exists (select 1 from public.banca_collegamenti k
                        where k.fattura_id = x.id and k.annullato_il is null)
    ),
    combo as (
      select array[a.rn, b.rn] as idx, a.imp_f + b.imp_f as tot
      from f a join f b on b.rn > a.rn
      where (select count(*) from f) <= 10
      union all
      select array[a.rn, b.rn, c2.rn], a.imp_f + b.imp_f + c2.imp_f
      from f a join f b on b.rn > a.rn join f c2 on c2.rn > b.rn
      where (select count(*) from f) <= 10
      union all
      select array[a.rn, b.rn, c2.rn, d.rn], a.imp_f + b.imp_f + c2.imp_f + d.imp_f
      from f a join f b on b.rn > a.rn join f c2 on c2.rn > b.rn join f d on d.rn > c2.rn
      where (select count(*) from f) <= 10
    ),
    ok as (
      select idx from combo
      where abs(tot - r.imp) <= 0.005 * array_length(idx, 1)
    ),
    uno as (
      select idx from ok where (select count(*) from ok) = 1
    )
    select 'una_fattura_piu_fatture'::text,
           array[r.mid],
           (select array_agg(f.fid order by f.rn) from f, uno u where f.rn = any(u.idx)),
           r.imp
    from uno;
  end loop;
end;
$$;

comment on function public.assegni_gruppi_proposte() is
  'Sola lettura: proposte di abbinamento assegni (gruppi/somme e un assegno per più fatture). Solo combinazioni uniche.';

create or replace function public.assegni_gruppi_applica()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare p record; n integer := 0; mid bigint; fid uuid;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato';
  end if;

  for p in select * from public.assegni_gruppi_proposte() loop
    if p.livello = 'assegni_una_fattura' then
      -- ogni assegno del gruppo collegato alla fattura, con il suo importo
      foreach mid in array p.movimento_ids loop
        insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
        select mid, p.fattura_ids[1], b.importo, 'automatico',
               'Assegni dello stesso fornitore: la somma è la fattura (gruppo automatico)'
        from public.assegni_banca b where b.movimento_id = mid;
        n := n + 1;
      end loop;
    else
      -- un assegno che copre più fatture: una riga per fattura, con la sua quota
      foreach fid in array p.fattura_ids loop
        insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
        select p.movimento_ids[1], fid, coalesce(x.netto_da_pagare, x.totale), 'automatico',
               'Un assegno copre più fatture dello stesso fornitore (somma automatica)'
        from public.fatture x where x.id = fid;
        n := n + 1;
      end loop;
    end if;
  end loop;
  return n;
end;
$$;

comment on function public.assegni_gruppi_applica() is
  'Scrive le proposte di assegni_gruppi_proposte() in banca_collegamenti. Non cancella mai nulla.';
