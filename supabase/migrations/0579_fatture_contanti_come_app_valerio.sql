-- 0579: le 38 fatture con fornitore «cassa» (stato `cassa_dichiarata`) si guardano come le scrive l'app «Fatture Ceraldi» di Valerio
-- (backup_fatture_ceraldi_2026-11-20.json): ogni fattura ha il suo metodo di pagamento («contanti») e il suo stato («pagata»).
-- Risposta del titolare (21/11/2026): «per le 38 fatture in contanti segui il github di Valerio, leggi là dentro come sono scritte le fatture».
-- Esito del confronto (stesso fornitore, numero e importo): 27 sono nell'app come «contanti» + «pagata» -> `pagata_contanti`;
-- 10 non sono nell'app e 1 (Anthirat 003323/26) nell'app è «bonifico», «da pagare» -> `cassa_da_verificare` (restano in «Da collegare»).
-- Nessun movimento di Prima nota è scritto: la prova è la riga della tabella `fatture_contanti_app`, con l'origine scritta dall'app (xml = metodo letto dal file XML).
create table if not exists public.fatture_contanti_app (
  fattura_id uuid primary key references public.fatture(id),
  fonte text not null,
  numero_app text,
  origine_app text,
  registrato_il timestamptz not null default now()
);
alter table public.fatture_contanti_app enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'fatture_contanti_app' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.fatture_contanti_app for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
grant select on public.fatture_contanti_app to authenticated;

insert into public.fatture_contanti_app (fattura_id, fonte, numero_app, origine_app)
select f.id, 'app Fatture Ceraldi, backup del 20/11/2026: contanti, pagata', v.numero_app, v.origine
from (values
  ('06356400637', 'V1024387', 995.55, '024387', 'non indicata'),
  ('00417910635', '173/2026', 441.25, '173/2026', 'xml'),
  ('02936711213', '17204', 764.99, '17204', 'xml'),
  ('06523851217', '1687', 20.90, '1687', 'xml'),
  ('06626921214', '1/9187', 180.56, '1/9187', 'xml'),
  ('06626921214', '1/9194', 109.80, '1/9194', 'xml'),
  ('07593261212', '248/', 3.40, '248/', 'xml'),
  ('06523851217', '1701', 82.78, '1701', 'xml'),
  ('06626921214', '1/9244', 42.70, '1/9244', 'xml'),
  ('06523851217', '1740', 12.22, '1740', 'xml'),
  ('07683401215', '575/FS', 7.00, '575/FS', 'xml'),
  ('07593261212', '250/', 3.48, '250/', 'xml'),
  ('05157530634', '6171', 33.07, '6171', 'xml'),
  ('06523851217', '1770', 77.65, '1770', 'xml'),
  ('07593261212', '252/', 5.48, '252/', 'xml'),
  ('00417910635', '184/2026', 78.95, '184/2026', 'xml'),
  ('06523851217', '1810', 16.12, '1810', 'xml'),
  ('05255931213', '57254/00', 243.01, '57254/00', 'xml'),
  ('07683401215', '581/FS', 6.90, '581/FS', 'xml'),
  ('07593261212', '254/', 4.65, '254/', 'xml'),
  ('07593261212', '255/', 3.54, '255/', 'xml'),
  ('07683401215', '585/FS', 10.00, '585/FS', 'xml'),
  ('07683401215', '583/FS', 5.50, '583/FS', 'xml'),
  ('05157530634', '6284', 33.07, '6284', 'xml'),
  ('07489941216', '26566525100020@13760', 14.76, '26566525100020@13760', 'xml'),
  ('07593261212', '259/', 2.30, '259/', 'xml'),
  ('07593261212', '262/', 2.47, '262/', 'xml')
) as v(piva, numero, importo, numero_app, origine)
join public.soggetti s on s.partita_iva = v.piva
join public.fatture f on f.soggetto_id = s.id and f.verso = 'ricevuta' and f.numero = v.numero and abs(f.totale - v.importo) < 0.02
on conflict (fattura_id) do nothing;

-- Stato delle fatture: «pagata_contanti» (fornitore «cassa» e fattura registrata come contanti-pagata dall'app) e «cassa_da_verificare» (il resto).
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
                  WHERE ((c.fattura_id = f.id) AND c.valido)), (0)::numeric) AS compensato,
            COALESCE(( SELECT sum(cp.importo) AS sum
                   FROM pagamenti_carte_personali cp
                  WHERE ((cp.fattura_id = f.id) AND (cp.annullato_il IS NULL))), (0)::numeric) AS carte_personali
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
            f.carte_personali,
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
            WHEN ((compensato > (0)::numeric) AND (((collegato + dichiarato) + compensato) >= (dovuto - 0.005))) THEN 'compensata_nota_credito'::text
            WHEN ((carte_personali > (0)::numeric) AND ((((collegato + dichiarato) + compensato) + carte_personali) >= (dovuto - 0.005))) THEN 'pagata_carta_personale'::text
            WHEN ((((collegato + dichiarato) + carte_personali) >= (dovuto - 0.105)) AND (((collegato + dichiarato) + carte_personali) > (0)::numeric)) THEN 'pagata_differenza_minima'::text
            WHEN (((collegato + dichiarato) + carte_personali) > (0)::numeric) THEN 'pagata_in_parte'::text
            WHEN (metodo = 'non si paga'::text) THEN 'non_da_pagare'::text
            WHEN ((metodo = 'cassa'::text) AND EXISTS (SELECT 1 FROM public.fatture_contanti_app ca WHERE ca.fattura_id = x.id)) THEN 'pagata_contanti'::text
            WHEN (metodo = 'cassa'::text) THEN 'cassa_da_verificare'::text
            WHEN (metodo IS NULL) THEN 'senza_metodo'::text
            WHEN (metodo = 'misto'::text) THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato,
    carte_personali
   FROM x;
create or replace view public.fatture_da_collegare_dettaglio with (security_invoker = true) as
with u as (select max(data_contabile) as ultimo from public.movimenti_banca),
d as (
  select c.id as fattura_id, c.numero, c.data, c.soggetto_id, c.denominazione, c.stato, c.metodo, c.dovuto, c.collegato, c.dichiarato,
         round(c.dovuto - c.collegato - c.dichiarato, 2) as resta,
         sc.scadenza, sc.modalita
  from public.fatture_pagamento_controllo c
  left join lateral (select min(x.scadenza) as scadenza, string_agg(distinct x.modalita, ', ') as modalita
                       from public.fatture_scadenze x where x.fattura_id = c.id) sc on true
  where c.stato in ('banca_da_collegare', 'misto_da_decidere', 'pagata_in_parte', 'senza_metodo', 'cassa_da_verificare')
)
select d.fattura_id, d.numero, d.data, d.soggetto_id, d.denominazione, d.stato, d.metodo, d.dovuto, d.collegato, d.dichiarato, d.resta,
       d.scadenza, d.modalita,
       case d.modalita when 'MP01' then 'contanti' when 'MP02' then 'assegno' when 'MP05' then 'bonifico' when 'MP08' then 'carta di pagamento'
            when 'MP12' then 'Ri.Ba.' when 'MP18' then 'bollettino bancario' when 'MP19' then 'addebito SEPA' when 'MP20' then 'addebito SEPA' else d.modalita end as modalita_nome,
       u.ultimo as ultimo_movimento_banca,
       case
         when d.stato = 'pagata_in_parte' then 'parziale'
         when d.stato = 'cassa_da_verificare' then 'contanti_da_verificare'
         when d.scadenza > u.ultimo or (d.scadenza is null and d.data >= u.ultimo) then 'non_ancora_scaduta'
         when d.modalita = 'MP01' then 'contanti_in_fattura'
         when d.modalita = 'MP02' then 'assegno_non_trovato'
         when d.modalita = 'MP08' then 'carta'
         when d.modalita = 'MP05' then 'bonifico_non_trovato'
         when d.modalita in ('MP12', 'MP18', 'MP19', 'MP20') then 'addebito_non_trovato'
         else 'senza_modalita'
       end as classe,
       case
         when d.stato = 'pagata_in_parte' then 'Pagata solo in parte: restano ' || replace(d.resta::text, '.', ',') || ' €. Può mancare un pagamento, o esserci un reso, uno sconto o una nota di credito.'
         when d.stato = 'cassa_da_verificare' then 'Il fornitore è «cassa» nelle regole, ma nell''app di Valerio questa fattura non risulta pagata in contanti (non c''è, o è un altro metodo). Se l''hai pagata in cassa, dichiarala in Prima nota.'
         when d.scadenza > u.ultimo or (d.scadenza is null and d.data >= u.ultimo) then 'Non ancora scaduta (l''ultimo movimento in banca è del ' || to_char(u.ultimo, 'DD/MM/YYYY') || '): nessun problema per ora.'
         when d.modalita = 'MP01' then 'La fattura indica contanti. Se è stata pagata in cassa va dichiarata in Prima nota; il fornitore è «misto» o «banca» nelle regole.'
         when d.modalita = 'MP02' then 'La fattura indica assegno: nel registro non c''è un assegno di questo importo.'
         when d.modalita = 'MP08' then 'La fattura indica carta di pagamento: guarda gli estratti della carta, non il conto.'
         when d.modalita = 'MP05' then 'La fattura indica bonifico: in banca non c''è un bonifico con questo importo né una somma di fatture dello stesso fornitore.'
         when d.modalita in ('MP12', 'MP18', 'MP19', 'MP20') then 'La fattura indica addebito in conto: in banca non c''è l''addebito con questo importo.'
         else 'La fattura non dice come si paga e in banca non c''è un movimento con questo importo.'
       end as perche
from d cross join u;

-- «Fatture da collegare a un pagamento» nel riepilogo degli avvisi: ora conta le fatture «cassa da verificare» (non più il vecchio stato «cassa dichiarata»).
create or replace function public.alert_riepilogo()
 returns table(gravita text, titolo text, quantita bigint, dettaglio text, pannello text)
 language sql stable set search_path to 'public' as $function$
  select 'alta'::text, 'Registrazioni con fattura non ancora letta'::text, count(*)::bigint, 'La fattura non è ancora arrivata alla lettura: la registrazione resta in sospeso'::text, 'primanota'::text from prima_nota_scarti where risolto_il is null having count(*) > 0
  union all select 'media', 'Fatture da collegare a un pagamento', count(*), 'Stati: banca da collegare, cassa da verificare, misto da decidere', 'dapagare' from fatture_pagamento_controllo where stato in ('banca_da_collegare','misto_da_decidere','cassa_da_verificare') having count(*) > 0
  union all select 'media', 'Avvisi aperti (cartelle, atti, scadenze)', count(*), 'Da chiudere quando pagati o risolti', 'avvisi' from avvisi where chiuso_il is null having count(*) > 0
  union all select 'bassa', 'Documenti letti e non ancora guardati', count(*), 'Senza categoria', 'stato' from documenti where letto_il is not null and guardato_il is null and categoria is null having count(*) > 0
  union all select 'bassa', 'Documenti scartati dalla lettura', count(*), 'Da rivedere con il motivo', 'stato' from documenti where esito_lettura = 'scartato' having count(*) > 0;
$function$;
