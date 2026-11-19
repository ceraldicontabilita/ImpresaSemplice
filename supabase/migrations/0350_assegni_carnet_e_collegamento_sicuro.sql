-- 0350: assegni (19/11/2026, richiesta del titolare con la schermata «Assegni»).
-- 1) Il titolare non deve confermare le associazioni «uguale al centesimo, una sola fattura»: il collegamento si fa da solo (esito «automatico»)
--    e non resta in attesa di conferma. Le 7 già in attesa sono confermate (regola del 19/11/2026).
-- 2) Genera carnet: dal primo numero si creano 10 assegni (numeri consecutivi, stessa lunghezza con gli zeri). Restano «da compilare»
--    (senza beneficiario e senza importo) finché il titolare non li compila.
-- 3) Compila assegno: beneficiario, importo e causale; il gestionale cerca da solo la fattura di quel fornitore con lo stesso importo
--    (una sola possibile) e la lega in anticipo all'assegno (tabella assegni_fatture).
-- 4) Quando l'assegno compare nell'estratto della banca, numero e importo coincidono con quanto compilato: collegamento certo, senza domande.
-- 5) La vista assegni_banca ha una colonna in più, «fatture_fornitori» (fornitore e numero fattura): la pagina non mostra più solo il numero.
-- 6) Acceso il cron assegni-esatti (ogni 15 minuti).
-- Nessuna parola di cancellazione.

alter table public.assegni add column if not exists carnet text;

create or replace view public.assegni_banca with (security_invoker = true) as
 WITH m AS (
         SELECT b.id AS movimento_id,
            b.data_contabile AS data,
            abs(b.importo) AS importo,
            b.descrizione,
            (regexp_match(b.descrizione, 'ASSEGNO\s+N\.?\s*(\d+)'::text, 'i'::text))[1] AS numero
           FROM movimenti_banca b
          WHERE b.importo < 0::numeric AND b.descrizione ~* 'ASSEGNO\s+N\.?\s*\d+'::text
        ), c AS (
         SELECT m.movimento_id,
            m.data,
            m.importo,
            m.descrizione,
            m.numero,
            (( SELECT count(*) AS count
                   FROM m m2
                  WHERE m2.numero = m.numero))::integer AS volte,
            COALESCE(( SELECT sum(k.importo) AS sum
                   FROM banca_collegamenti k
                  WHERE k.movimento_id = m.movimento_id AND k.annullato_il IS NULL), 0::numeric) AS collegato,
            ( SELECT string_agg(f.numero, ', '::text ORDER BY f.data) AS string_agg
                   FROM banca_collegamenti k
                     JOIN fatture f ON f.id = k.fattura_id
                  WHERE k.movimento_id = m.movimento_id AND k.annullato_il IS NULL) AS fatture,
            ( SELECT string_agg(s.denominazione || ' · fatt. ' || f.numero, '; '::text ORDER BY f.data) AS string_agg
                   FROM banca_collegamenti k
                     JOIN fatture f ON f.id = k.fattura_id
                     JOIN soggetti s ON s.id = f.soggetto_id
                  WHERE k.movimento_id = m.movimento_id AND k.annullato_il IS NULL) AS fatture_fornitori
           FROM m
        )
 SELECT c.movimento_id,
    c.data,
    c.numero,
    c.importo,
    c.descrizione,
    c.volte,
    c.collegato,
    c.fatture,
    a.id AS assegno_id,
    a.beneficiario,
    a.importo AS importo_registrato,
        CASE
            WHEN c.volte > 1 THEN 'duplicato'::text
            WHEN a.importo IS NOT NULL AND a.importo <> c.importo THEN 'importo_diverso'::text
            WHEN c.collegato >= (c.importo - 0.005) THEN 'riconciliato'::text
            WHEN c.collegato > 0::numeric THEN 'collegato_in_parte'::text
            WHEN a.id IS NULL THEN 'non_registrato'::text
            ELSE 'registrato_da_collegare'::text
        END AS stato,
    c.fatture_fornitori
   FROM c
     LEFT JOIN assegni a ON a.numero = c.numero;

-- Genera carnet: dal primo numero crea p_quanti assegni consecutivi (default 10).
create or replace function public.assegni_genera_carnet(p_primo text, p_quanti integer default 10)
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer := 0; larghezza integer; base numeric; i integer; num text;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  p_primo := btrim(coalesce(p_primo, ''));
  if p_primo !~ '^[0-9]{4,15}$' then raise exception 'Il numero del primo assegno ha solo cifre, con gli zeri iniziali (per esempio 0208771001)'; end if;
  if p_quanti < 1 or p_quanti > 50 then raise exception 'Da 1 a 50 assegni'; end if;
  larghezza := length(p_primo); base := p_primo::numeric;
  for i in 0 .. p_quanti - 1 loop
    num := lpad((base + i)::text, larghezza, '0');
    insert into public.assegni (numero, stato, carnet, nota) values (num, 'emesso', p_primo, 'Carnet dal n. ' || p_primo)
    on conflict (numero) do nothing;
    if found then n := n + 1; end if;
  end loop;
  return n;
end $$;
revoke all on function public.assegni_genera_carnet(text, integer) from public, anon;
grant execute on function public.assegni_genera_carnet(text, integer) to authenticated;

-- Compila assegno: beneficiario, importo, causale; lega in anticipo la fattura se è una sola con quell'importo.
create or replace function public.assegno_compila(p_numero text, p_beneficiario text, p_importo numeric, p_causale text default null)
returns text language plpgsql security definer set search_path = '' as $$
declare a record; sogg uuid; fatt record; quante integer;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_importo is null or p_importo <= 0 then raise exception 'Scrivi l''importo dell''assegno'; end if;
  if btrim(coalesce(p_beneficiario, '')) = '' then raise exception 'Scrivi il beneficiario'; end if;
  select * into a from public.assegni where numero = p_numero;
  if not found then raise exception 'Assegno % non trovato', p_numero; end if;
  -- fornitore: nome uguale; se non c'è, un solo nome che lo contiene
  select id into sogg from public.soggetti where lower(denominazione) = lower(btrim(p_beneficiario)) limit 2;
  if (select count(*) from public.soggetti where lower(denominazione) = lower(btrim(p_beneficiario))) <> 1 then
    sogg := null;
    if (select count(*) from public.soggetti where denominazione ilike '%' || btrim(p_beneficiario) || '%') = 1 then
      select id into sogg from public.soggetti where denominazione ilike '%' || btrim(p_beneficiario) || '%';
    end if;
  end if;
  update public.assegni set beneficiario = btrim(p_beneficiario), importo = p_importo, causale = coalesce(nullif(btrim(coalesce(p_causale, '')), ''), causale),
         soggetto_id = coalesce(sogg, soggetto_id), stato = 'compilato' where id = a.id;
  if sogg is null then return 'Salvato. Fornitore non riconosciuto dal nome: il collegamento alla fattura si farà quando l''assegno arriva in banca (importo uguale, una sola fattura).'; end if;
  select count(*) into quante from public.fatture f
   where f.soggetto_id = sogg and f.verso = 'ricevuta' and not coalesce(f.nota_credito, false) and coalesce(f.netto_da_pagare, f.totale) = p_importo
     and not exists (select 1 from public.banca_collegamenti k where k.fattura_id = f.id and k.annullato_il is null)
     and not exists (select 1 from public.assegni_fatture x where x.fattura_id = f.id and x.assegno_id <> a.id);
  if quante = 1 then
    select f.* into fatt from public.fatture f
     where f.soggetto_id = sogg and f.verso = 'ricevuta' and not coalesce(f.nota_credito, false) and coalesce(f.netto_da_pagare, f.totale) = p_importo
       and not exists (select 1 from public.banca_collegamenti k where k.fattura_id = f.id and k.annullato_il is null)
       and not exists (select 1 from public.assegni_fatture x where x.fattura_id = f.id and x.assegno_id <> a.id);
    insert into public.assegni_fatture (assegno_id, fattura_id, importo) values (a.id, fatt.id, p_importo) on conflict do nothing;
    return 'Salvato e legato alla fattura ' || fatt.numero || ' del ' || to_char(fatt.data, 'DD/MM/YYYY') || ': quando l''assegno arriva in banca si collega da solo.';
  elsif quante = 0 then return 'Salvato. Nessuna fattura di questo fornitore con questo importo: se è un acconto o una fattura non ancora arrivata, si collega quando l''assegno è in banca.';
  else return 'Salvato. Ci sono ' || quante || ' fatture di questo fornitore con lo stesso importo: indica la causale con il numero della fattura.'; end if;
end $$;
revoke all on function public.assegno_compila(text, text, numeric, text) from public, anon;
grant execute on function public.assegno_compila(text, text, numeric, text) to authenticated;

-- Collegamento automatico: prima gli assegni compilati dal titolare con la fattura legata, poi «importo uguale, una sola fattura».
-- Niente più conferma del titolare.
create or replace function public.assegni_aggancia_esatti()
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer := 0; r record;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  -- 1) assegno compilato dal titolare con la fattura legata: numero e importo coincidono con l'estratto
  for r in
    select b.movimento_id, b.numero, x.fattura_id, x.importo
    from public.assegni_banca b
    join public.assegni a on a.id = b.assegno_id
    join public.assegni_fatture x on x.assegno_id = a.id
    where b.data >= date '2026-01-01' and b.collegato = 0 and b.volte = 1 and a.importo = b.importo
      and (select coalesce(sum(x2.importo), 0) from public.assegni_fatture x2 where x2.assegno_id = a.id) = b.importo
      and not exists (select 1 from public.banca_collegamenti k where k.fattura_id = x.fattura_id and k.annullato_il is null)
  loop
    insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
    values (r.movimento_id, r.fattura_id, r.importo, 'automatico', 'Assegno n. ' || r.numero || ': compilato dal titolare con questa fattura, numero e importo coincidono con la banca');
    n := n + 1;
  end loop;
  -- 2) importo uguale al centesimo, una sola fattura possibile
  for r in
    with a as (
      select b.movimento_id, b.numero, b.data, b.importo
      from public.assegni_banca b
      where b.data >= date '2026-01-01' and b.collegato = 0 and b.volte = 1
        and (b.importo_registrato is null or b.importo_registrato = b.importo)
    ), c as (
      select a.movimento_id, a.numero, a.importo, f.id as fattura_id,
             count(*) over (partition by a.movimento_id) as cand_mov,
             count(*) over (partition by f.id) as mov_fatt
      from a
      join public.fatture f
        on f.verso = 'ricevuta' and f.data >= date '2025-01-01' and not coalesce(f.nota_credito, false)
       and coalesce(f.netto_da_pagare, f.totale) = a.importo
       and f.data <= a.data and f.data >= a.data - 150
      where not exists (select 1 from public.banca_collegamenti k where k.fattura_id = f.id and k.annullato_il is null)
        and not exists (select 1 from public.fornitori_anagrafica g where g.soggetto_id = f.soggetto_id and g.metodo = 'non si paga')
        and not exists (
          select 1 from public.report_fatture_2026 rp
          where rp.movimenti like '%' || a.numero || '%'
            and f.numero not like '%' || rp.numero)
        and not exists (
          select 1 from public.banca_collegamenti_conferme cf
          join public.banca_collegamenti k2 on k2.id = cf.collegamento_id
          where k2.movimento_id = a.movimento_id and k2.annullato_il is not null)
    )
    select * from c where cand_mov = 1 and mov_fatt = 1
  loop
    insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
    values (r.movimento_id, r.fattura_id, r.importo, 'automatico',
            'Assegno n. ' || r.numero || ': importo uguale al centesimo, una sola fattura possibile (collegato da solo)');
    n := n + 1;
  end loop;
  return n;
end $$;

-- Le associazioni già in attesa seguono la stessa regola: confermate.
update public.banca_collegamenti_conferme set confermato_il = now(), confermato_da = 'automatico (regola del 19/11/2026)' where confermato_il is null;

-- Cron acceso (ogni 15 minuti).
do $$
begin
  perform cron.alter_job((select jobid from cron.job where jobname = 'assegni-esatti'), active := true);
end $$;
