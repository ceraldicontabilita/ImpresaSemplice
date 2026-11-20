-- 0500: fatture compensate con una nota di credito (20/11/2026). Kimbo fattura i pallet Epal (NolPal) e li riaccredita con una nota di credito dello stesso importo quando rientrano:
-- 0070019612 del 10/06/2026 (1.247,46) ↔ nota di credito 0070020765 del 18/06/2026 (1.247,46); 0070017954 del 27/05/2026 (1.746,45) ↔ nota di credito 0070023803 del 14/07/2026 (1.746,45)
-- (l'altra fattura da 1.746,45, la 0070021988 del 29/06, è già «pagata dichiarata» dal titolare). Stessa causale «Merce viaggiante su pallets… Epal di proprietà NolPal», stesso importo. La 0070037401 dell'11/11 (751,38) non ha ancora la nota di credito: resta da decidere.
-- Tabella nuova fatture_compensate (mai cancellata: valido = false), stato nuovo «compensata_nota_credito» nella vista fatture_pagamento_controllo (colonna compensato in fondo). Nessun drop, nessuna cancellazione.
create table if not exists public.fatture_compensate (
  id bigserial primary key,
  fattura_id uuid not null references public.fatture(id),
  nota_credito_id uuid not null references public.fatture(id),
  importo numeric(12,2) not null check (importo > 0),
  motivo text,
  valido boolean not null default true,
  creato_il timestamptz not null default now()
);
create unique index if not exists fatture_compensate_unica on public.fatture_compensate (fattura_id, nota_credito_id) where valido;
alter table public.fatture_compensate enable row level security;
do $mig$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'fatture_compensate' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.fatture_compensate for select using ((select public.ammesso()));
  end if;
end $mig$;

create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
 WITH m AS (
         SELECT fornitori_anagrafica.partita_iva,
            chiave_nome(fornitori_anagrafica.nome) AS nome_chiave,
            fornitori_anagrafica.metodo,
            1 AS priorita
           FROM fornitori_anagrafica
          WHERE (fornitori_anagrafica.metodo IS NOT NULL)
        UNION ALL
         SELECT fornitori_metodi_pagamento.partita_iva,
            chiave_nome(fornitori_metodi_pagamento.nome) AS chiave_nome,
            fornitori_metodi_pagamento.metodo,
            2
           FROM fornitori_metodi_pagamento
        ), f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE ((b.fattura_id = f.id) AND (b.annullato_il IS NULL))), (0)::numeric) AS collegato,
            COALESCE(( SELECT sum((- p.importo)) AS sum
                   FROM prima_nota p
                  WHERE ((p.fattura_id = f.id) AND (p.annullato_il IS NULL) AND (p.esito = 'dichiarato'::text))), (0)::numeric) AS dichiarato,
            COALESCE(( SELECT sum(c.importo) AS sum
                   FROM fatture_compensate c
                  WHERE ((c.fattura_id = f.id) AND c.valido)), (0)::numeric) AS compensato
           FROM (fatture f
             JOIN soggetti s ON ((s.id = f.soggetto_id)))
          WHERE ((f.verso = 'ricevuta'::text) AND (f.data >= '2026-01-01'::date) AND (NOT COALESCE(f.nota_credito, false)))
        ), x AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            f.denominazione,
            f.partita_iva,
            f.totale,
            f.dovuto,
            f.collegato,
            f.dichiarato,
            f.compensato,
            COALESCE(mp.metodo, mn.metodo) AS metodo
           FROM ((f
             LEFT JOIN LATERAL ( SELECT m.metodo
                   FROM m
                  WHERE (m.partita_iva = f.partita_iva)
                  ORDER BY m.priorita
                 LIMIT 1) mp ON (true))
             LEFT JOIN LATERAL ( SELECT m.metodo
                   FROM m
                  WHERE ((m.partita_iva IS NULL) AND (m.nome_chiave = chiave_nome(f.denominazione)))
                  ORDER BY m.priorita
                 LIMIT 1) mn ON (true))
        )
 SELECT id,
    numero,
    data,
    soggetto_id,
    denominazione,
    partita_iva,
    totale,
    dovuto,
    collegato,
    metodo,
        CASE
            WHEN (collegato >= (dovuto - 0.005)) THEN 'pagata_in_banca'::text
            WHEN (((collegato + dichiarato) >= (dovuto - 0.005)) AND (dichiarato > (0)::numeric)) THEN 'pagata_dichiarata'::text
            WHEN ((compensato > (0)::numeric) AND ((collegato + dichiarato + compensato) >= (dovuto - 0.005))) THEN 'compensata_nota_credito'::text
            WHEN ((collegato + dichiarato) >= (dovuto - 0.105)) AND ((collegato + dichiarato) > (0)::numeric) THEN 'pagata_differenza_minima'::text
            WHEN ((collegato + dichiarato) > (0)::numeric) THEN 'pagata_in_parte'::text
            WHEN (metodo = 'non si paga'::text) THEN 'non_da_pagare'::text
            WHEN (metodo = 'cassa'::text) THEN 'cassa_dichiarata'::text
            WHEN (metodo IS NULL) THEN 'senza_metodo'::text
            WHEN (metodo = 'misto'::text) THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato
   FROM x;


insert into public.fatture_compensate (fattura_id, nota_credito_id, importo, motivo)
select f.id, n.id, f.totale, 'pallet Epal NolPal: fattura compensata dalla nota di credito dello stesso importo (controllo del 20/11/2026)'
from (values ('0070019612', '0070020765'), ('0070017954', '0070023803')) as v(fatt, nc)
join public.soggetti s on s.denominazione ilike '%kimbo%'
join public.fatture f on f.soggetto_id = s.id and f.numero = v.fatt and f.verso = 'ricevuta'
join public.fatture n on n.soggetto_id = s.id and n.numero = v.nc and n.verso = 'ricevuta' and coalesce(n.nota_credito, false) and n.totale = f.totale
where not exists (select 1 from public.fatture_compensate c where c.fattura_id = f.id and c.nota_credito_id = n.id and c.valido);
