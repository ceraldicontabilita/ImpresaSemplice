create or replace view public.fatture_da_collegare_dettaglio with (security_invoker=true) as
 WITH u AS (
         SELECT max(movimenti_banca.data_contabile) AS ultimo
           FROM movimenti_banca
        ), d AS (
         SELECT c.id AS fattura_id,
            c.numero,
            c.data,
            c.soggetto_id,
            c.denominazione,
            c.stato,
            c.metodo,
            c.dovuto,
            c.collegato,
            c.dichiarato,
            round(c.dovuto - c.collegato - c.dichiarato - c.compensato - c.carte_personali, 2) AS resta
           FROM fatture_pagamento_controllo c
          WHERE c.stato = ANY (ARRAY['banca_da_collegare'::text, 'misto_da_decidere'::text, 'pagata_in_parte'::text, 'senza_metodo'::text, 'cassa_da_verificare'::text])
        ), r AS (
         SELECT d.fattura_id,
            d.numero,
            d.data,
            d.soggetto_id,
            d.denominazione,
            d.stato,
            d.metodo,
            d.dovuto,
            d.collegato,
            d.dichiarato,
            d.resta,
            ( SELECT count(*) AS count
                   FROM movimenti_banca m
                  WHERE m.importo < 0::numeric AND abs((- m.importo) - d.resta) < 0.02 AND m.data_contabile >= (d.data - 10)) AS n_banca,
            ( SELECT count(*) AS count
                   FROM assegni a
                  WHERE a.importo IS NOT NULL AND abs(a.importo - d.resta) < 0.02) AS n_assegni,
            ( SELECT count(*) AS count
                   FROM movimenti_sumup s
                  WHERE s.importo < 0::numeric AND abs((- s.importo) - d.resta) < 0.02 AND s.data >= (d.data - 10)) AS n_sumup,
            ( SELECT count(*) AS count
                   FROM paypal_movimenti p
                  WHERE p.netto < 0::numeric AND abs((- p.netto) - d.resta) < 0.02 AND p.data >= (d.data - 10)) AS n_paypal,
            ( SELECT count(*) AS count
                   FROM fatture nc
                  WHERE nc.soggetto_id = d.soggetto_id AND (COALESCE(nc.nota_credito, false) OR (nc.tipo_documento = ANY (ARRAY['TD04'::text, 'TD08'::text]))) AND nc.data >= '2026-01-01'::date) AS n_note_credito
           FROM d
        )
 SELECT r.fattura_id,
    r.numero,
    r.data,
    r.soggetto_id,
    r.denominazione,
    r.stato,
    r.metodo,
    r.dovuto,
    r.collegato,
    r.dichiarato,
    r.resta,
    NULL::date AS scadenza,
    NULL::text AS modalita,
    NULL::text AS modalita_nome,
    u.ultimo AS ultimo_movimento_banca,
        CASE
            WHEN prova.documento is not null THEN 'quote_da_ripartire'::text
            WHEN r.stato = 'pagata_in_parte'::text THEN 'parziale'::text
            WHEN r.stato = 'cassa_da_verificare'::text THEN 'contanti_da_verificare'::text
            WHEN r.data >= u.ultimo THEN 'recente'::text
            WHEN r.stato = 'banca_da_collegare'::text THEN 'banca_non_trovato'::text
            WHEN r.stato = 'misto_da_decidere'::text THEN 'metodo_misto'::text
            ELSE 'senza_metodo'::text
        END AS classe,
        CASE
            WHEN prova.documento is not null THEN 'Saldo documentato dalla distinta cumulativa. Ripartire le quote di banca e nota di credito.'::text
            WHEN r.stato = 'pagata_in_parte'::text THEN ('Residuo da giustificare: '::text || replace(r.resta::text, '.'::text, ','::text)) || ' €. Già detratti i pagamenti e le note di credito registrati.'::text
            WHEN r.stato = 'cassa_da_verificare'::text THEN 'Il fornitore è «cassa» nell''anagrafica, ma nell''app di Valerio questa fattura non risulta pagata in contanti (non c''è, o è un altro metodo). Se l''hai pagata in cassa, confermala qui sotto.'::text
            WHEN r.data >= u.ultimo THEN ('Fattura recente (non è anteriore all''ultimo movimento in banca, del '::text || to_char(u.ultimo::timestamp with time zone, 'DD/MM/YYYY'::text)) || '): il pagamento può non essere ancora arrivato.'::text
            ELSE (((((((((((((('Metodo del fornitore (anagrafica): '::text || COALESCE(r.metodo, 'non scritto'::text)) || '. Cercato un pagamento da '::text) || replace(r.resta::text, '.'::text, ','::text)) || ' €: banca '::text) || r.n_banca) || ', assegni '::text) || r.n_assegni) || ', SumUp '::text) || r.n_sumup) || ', PayPal '::text) || r.n_paypal) || '. Note di credito di questo fornitore nel 2026: '::text) || r.n_note_credito) || '. '::text) ||
            CASE
                WHEN r.metodo IS NULL THEN 'Il metodo del fornitore non è scritto: si imposta nell''anagrafica fornitori.'::text
                WHEN r.metodo = 'misto'::text THEN 'Il fornitore è «misto»: si decide fattura per fattura.'::text
                WHEN (r.n_banca + r.n_assegni + r.n_sumup + r.n_paypal) = 0 THEN 'Nessun pagamento trovato.'::text
                ELSE 'Ci sono movimenti con lo stesso importo: da controllare e collegare.'::text
            END
        END AS perche,
    (select p.drive_id from public.documenti_posizioni p where p.documento_id::text=prova.documento order by p.id limit 1) as distinta_drive_id
   FROM r
   CROSS JOIN u
   left join lateral (
  select c.a_id as documento
  from public.collegamenti c
  where c.da_tipo='fattura' and c.da_id=r.fattura_id::text and c.a_tipo='documento'
    and c.relazione='inclusa nella distinta cumulativa'
  order by c.id limit 1
) prova on true;

create or replace view public.controllo_mattina with (security_invoker=true) as
 WITH sdd AS (
         SELECT f.soggetto_id,
            count(*) AS n,
            max(m.data_contabile) AS ultimo_addebito
           FROM banca_collegamenti b
             JOIN movimenti_banca m ON m.id = b.movimento_id
             JOIN fatture f ON f.id = b.fattura_id
          WHERE b.annullato_il IS NULL AND (m.descrizione ~* '^sdd '::text OR m.descrizione ~* 'addebito diretto'::text) AND m.descrizione !~* 'paypal'::text AND m.descrizione !~* 'nexi'::text
          GROUP BY f.soggetto_id
         HAVING count(*) >= 2
        )
 SELECT c.fattura_id,
    c.numero,
    c.data,
    c.soggetto_id,
    c.denominazione,
    c.dovuto,
    c.collegato,
    c.dichiarato,
    c.stato,
    GREATEST(c.resta, 0::numeric)::numeric(14,2) AS residuo,
    CURRENT_DATE - c.data AS giorni,
        CASE
            WHEN c.classe='quote_da_ripartire' THEN 'quote_da_ripartire'::text
            WHEN s.soggetto_id IS NOT NULL AND c.stato = 'banca_da_collegare'::text AND (CURRENT_DATE - c.data) <= 45 THEN 'addebito_diretto_atteso'::text
            WHEN s.soggetto_id IS NOT NULL AND c.stato = 'banca_da_collegare'::text THEN 'addebito_diretto_in_ritardo'::text
            ELSE 'ancora_da_pagare'::text
        END AS tipo,
    s.ultimo_addebito
   FROM public.fatture_da_collegare_dettaglio c
     LEFT JOIN sdd s ON s.soggetto_id = c.soggetto_id
  WHERE c.stato = ANY (ARRAY['banca_da_collegare'::text, 'misto_da_decidere'::text, 'senza_metodo'::text, 'pagata_in_parte'::text]);

CREATE OR REPLACE FUNCTION privato.cose_da_guardare_interna()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cifre jsonb; v_voci jsonb := '[]'::jsonb; v_trib jsonb;
  n integer; x numeric; t text; t_auto integer;
begin
  select jsonb_build_array(
    jsonb_build_object('etichetta', 'F24 letti (senza doppi)', 'valore', (select count(*) from public.f24_unici)::text, 'nota', translate(to_char((select coalesce(sum(saldo), 0) from public.f24_unici), 'FM999G999G990'), ',.', '.,') || ' € di saldo'),
    jsonb_build_object('etichetta', 'F24 collegati alla banca', 'valore', (select count(*) from public.f24_movimenti where attivo)::text, 'nota', ''),
    jsonb_build_object('etichetta', 'Tributi: la cifra torna', 'valore', (select count(*) from public.tributi_fascicolo where controllo_importo = 'torna')::text, 'nota', ''),
    jsonb_build_object('etichetta', 'Promemoria aperti', 'valore', (select count(*) from public.promemoria_titolare where stato = 'aperto')::text, 'nota', '')) into v_cifre;

  select count(*), max(importo) into n, x from public.f24_banca_movimenti_senza_f24;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'banca_senza_f24', 'gravita', 'rosso', 'quanti', n, 'titolo', n || ' pagamenti in banca senza F24',
      'dettaglio', 'il più alto è di ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €: l''F24 manca in archivio o va collegato', 'pagina', 's6/f24'); end if;
  select count(*) into n from public.f24_unici f where f.saldo > 0 and f.data_versamento >= date '2017-10-02' and not exists (select 1 from public.f24_movimenti m where m.f24_id = f.id and m.attivo);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'f24_senza_banca', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' F24 senza movimento di banca',
      'dettaglio', 'aprili e usa «Cerca il movimento di banca»: molti sono F24 allo sportello 2017-2019', 'pagina', 's6/f24'); end if;
  select count(*), coalesce(sum(abs(differenza)), 0) into n, x from public.tributi_fascicolo where controllo_importo in ('pagato in più', 'pagato meno del dovuto');
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'tributi_importo', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' tributi con la cifra che non torna',
      'dettaglio', 'differenza totale ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €: pagato in più o in meno senza un ravvedimento che lo spieghi', 'pagina', 's5/tributi'); end if;
  select coalesce(sum(rate_scadute_da_associare), 0) into n from public.riscossione_rateizzi_elenco;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'rate_scadute', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' rate di rateizzo scadute senza pagamento collegato',
      'dettaglio', 'collega il bonifico, l''F24 o il bollettino dal dettaglio del piano', 'pagina', 's5/avvisi'); end if;
  select count(*) into n from privato.bonifici_dipendenti_da_associare_interna;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'bonifici_da_associare', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' bonifici a persone da associare',
      'dettaglio', 'scegli la persona: il bonifico entra come pagamento sulla sua posizione', 'pagina', 's12/fascicolo-paghe'); end if;
  select count(*) into n from public.unilav_letti where visto_il is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'unilav_da_vedere', 'gravita', 'info', 'quanti', n, 'titolo', n || case when n = 1 then ' comunicazione di lavoro da vedere' else ' comunicazioni di lavoro da vedere' end,
      'dettaglio', 'assunzioni, proroghe, cessazioni e dimissioni lette dalla posta', 'pagina', 's11/anagrafica'); end if;
  select count(*) into n from public.cedolini c join public.documenti_testo d on d.documento_id = c.documento_id
    where c.anno >= 2023 and (d.testo like '%STAMPA DI CONTROLLO%' or d.testo like '%Elaborazione di controllo%');
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'cedolini_controllo', 'gravita', 'info', 'quanti', n, 'titolo', n || ' cedolini con la stampa di controllo come PDF',
      'dettaglio', 'se arriva la versione definitiva sostituisce la stampa di controllo', 'pagina', 's12/cedolini'); end if;
  select count(*) into n from public.partitario_stipendi where nota like '[0653]%' or nota like '[0654]%';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'tredicesime_senza_pdf', 'gravita', 'info', 'quanti', n, 'titolo', n || ' cedolini di 13ª e 14ª senza PDF',
      'dettaglio', 'il netto è letto dall''elenco dello studio; il cedolino separato non è in archivio', 'pagina', 's12/fascicolo-paghe'); end if;


  -- Voci della vecchia pagina «Da fare» (Oggi), ora tutte qui: una sola pagina di partenza (tappa 3, 23/11/2026)
  select count(*), coalesce(sum(importo), 0) into n, x from public.fatture_da_pagare;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'fatture_senza_pagamento', 'gravita', 'rosso', 'quanti', n, 'titolo', n || case when n = 1 then ' fattura del 2026 senza pagamento registrato' else ' fatture del 2026 senza pagamento registrato' end, 'dettaglio', 'importo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €', 'pagina', 's3/pagare'); end if;
  select count(*), coalesce(sum(residuo), 0) into n, x from public.controllo_mattina where tipo = 'ancora_da_pagare';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'fatture_ancora_da_pagare', 'gravita', 'rosso', 'quanti', n, 'titolo', n || case when n = 1 then ' fattura ancora da pagare o da chiarire' else ' fatture ancora da pagare o da chiarire' end, 'dettaglio', 'residuo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €', 'pagina', 's3/collegare'); end if;
  select count(*), coalesce(sum(residuo),0) into n,x from public.controllo_mattina where tipo='quote_da_ripartire';
  if n>0 then v_voci:=v_voci||jsonb_build_object('chiave','fatture_quote_da_ripartire','gravita','info','quanti',n,'titolo','Saldo documentato, quote da ripartire','dettaglio',n||' fatture in distinta cumulativa','pagina','s3/collegare'); end if;
  select count(*), coalesce(sum(residuo), 0) into n, x from public.controllo_mattina where tipo = 'addebito_diretto_in_ritardo';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'addebiti_in_ritardo', 'gravita', 'rosso', 'quanti', n, 'titolo', n || case when n = 1 then ' addebito diretto non arrivato dopo oltre 45 giorni dalla fattura' else ' addebiti diretti non arrivati dopo oltre 45 giorni dalla fattura' end, 'dettaglio', 'residuo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €: da controllare in banca', 'pagina', 's3/collegare'); end if;
  select count(*), coalesce(sum(residuo), 0) into n, x from public.controllo_mattina where tipo = 'addebito_diretto_atteso';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'addebiti_attesi', 'gravita', 'info', 'quanti', n, 'titolo', n || case when n = 1 then ' addebito diretto non ancora scaduto' else ' addebiti diretti non ancora scaduti' end, 'dettaglio', 'residuo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €: si aspetta l''addebito in banca', 'pagina', 's3/collegare'); end if;
  select count(*), coalesce(sum(da_rimborsare), 0) into n, x from public.carte_personali_riepilogo where da_rimborsare > 0.004;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'carte_da_rimborsare', 'gravita', 'giallo', 'quanti', n, 'titolo', 'Da rimborsare con carte personali: ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €', 'dettaglio', 'registra il rimborso dalla cassa', 'pagina', 's3/cartepers'); end if;
  select count(*), count(*) filter (where automatica) into n, t_auto from public.ordini_carrello where ordine_id is null and rimossa_il is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'carrello_da_confermare', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' riga nel carrello da confermare' else ' righe nel carrello da confermare' end, 'dettaglio', t_auto || ' prodotti sotto scorta', 'pagina', 's14/ordini'); end if;
  select count(*) into n from public.lavagna_magazzino where stato = 'da_prendere';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'lavagna_da_prendere', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' prodotto sulla lavagna da prendere dal magazzino' else ' prodotti sulla lavagna da prendere dal magazzino' end, 'dettaglio', 'dalla lavagna del magazzino', 'pagina', 's14/lavagna'); end if;
  select count(*) into n from public.banco_giornata_elenco where not coalesce(chiuso, false) and data in ((now() at time zone 'Europe/Rome')::date, (now() at time zone 'Europe/Rome')::date - 1);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'banco_senza_venduti', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' prodotto mandato al banco senza i venduti registrati' else ' prodotti mandati al banco senza i venduti registrati' end, 'dettaglio', 'oggi e ieri', 'pagina', 's3/cassa'); end if;
  select count(*) into n from public.magazzino_articoli where prima_data is not null and ((now() at time zone 'Europe/Rome')::date - prima_data) > 30;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'magazzino_lotti_vecchi', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' articolo in magazzino con il lotto più vecchio oltre 30 giorni' else ' articoli in magazzino con il lotto più vecchio oltre 30 giorni' end, 'dettaglio', 'controlla scadenze e rotazione', 'pagina', 's14/magazzino'); end if;
  select count(*) into n from public.schede_tecniche_mancanti;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'schede_mancanti', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' prodotto usato nelle ricette senza scheda tecnica confermata' else ' prodotti usati nelle ricette senza scheda tecnica confermata' end, 'dettaglio', 'inseriscila o confermala dalle schede tecniche', 'pagina', 's14/associa'); end if;
  select count(*) into n from public.magazzino_articoli where nome_nostro_id is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'magazzino_senza_nome', 'gravita', 'info', 'quanti', n, 'titolo', n || case when n = 1 then ' articolo in magazzino senza nome nostro' else ' articoli in magazzino senza nome nostro' end, 'dettaglio', 'si associa dal dizionario', 'pagina', 's14/associa'); end if;
  select count(*) into n from public.dipendenti_elenco where attivo and not coalesce(pin_impostato, false);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'dipendenti_senza_pin', 'gravita', 'info', 'quanti', n, 'titolo', n || case when n = 1 then ' dipendente attivo senza PIN per il tablet' else ' dipendenti attivi senza PIN per il tablet' end, 'dettaglio', 'imposta il PIN dall''anagrafica', 'pagina', 's11/anagrafica'); end if;


  select coalesce(jsonb_agg(jsonb_build_object('etichetta', e, 'quanti', q) order by o), '[]'::jsonb) into v_trib
  from (select controllo_importo e, count(*) q, case controllo_importo when 'torna' then 1 when 'pagato in più (ravvedimento)' then 2 when 'pagato in più: dovuto provvisorio' then 3
                                                  when 'pagato in più' then 4 when 'pagato meno del dovuto' then 5 else 6 end o
        from public.tributi_fascicolo where controllo_importo is not null and controllo_importo <> 'pagato senza dovuto' group by 1) z;

  return jsonb_build_object('cifre', v_cifre, 'voci', v_voci, 'tributi', v_trib);
end $function$;

create or replace view public.sistema_letture with (security_invoker=true) as
 SELECT tipo_documento,
    count(*) AS n,
    count(*) FILTER (WHERE sottotipo IS NOT NULL) AS con_dettaglio,
    count(*) FILTER (WHERE esito_lettura = 'letto'::text) AS letti,
    count(*) FILTER (WHERE esito_lettura = 'conservato'::text) AS conservati,
    count(*) FILTER (WHERE esito_lettura = 'scartato'::text) AS scartati,
    count(*) filter (where esito_lettura='errore') as errori,
    count(*) filter (where esito_lettura='da_leggere') as in_attesa,
    min(creato_il) filter (where esito_lettura in ('errore','da_leggere')) as piu_vecchio_aperto
   FROM archivio_elenco
  GROUP BY tipo_documento;

select public.controllo_mattina_esegui();


create or replace view public.sistema_code_lettura with (security_invoker=true) as
with code as (
  select 'PDF' as coda, stato, esito, visto_il from public.drive_pdf
  union all
  select 'Altri file' as coda, stato, esito, visto_il from public.drive_file
), letture as (
  select *, case when stato='errore' or esito in ('errore','errore_tecnico') then 'errore'
                 when stato='fatto' then 'completato' else 'aperto' end as fase from code
)
select coda,count(*) filter(where fase='completato') as completati,
       count(*) filter(where fase='aperto') as in_attesa,count(*) filter(where fase='errore') as errori,
       min(visto_il) filter(where fase<>'completato') as aperto_dal
from letture group by coda;
grant select on public.sistema_code_lettura to authenticated,service_role;
