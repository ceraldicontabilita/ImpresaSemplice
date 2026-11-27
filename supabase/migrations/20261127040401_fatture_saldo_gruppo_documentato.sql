-- Esclude i saldi di gruppo documentati dalle proposte ordinarie senza inventare quote.
create or replace view public.fatture_pagamento_controllo with (security_invoker=true) as
 WITH f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            s.codice_fiscale,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE b.fattura_id = f.id AND b.annullato_il IS NULL), 0::numeric) AS collegato,
            COALESCE(( SELECT sum(- p.importo) AS sum
                   FROM prima_nota p
                  WHERE p.fattura_id = f.id AND p.annullato_il IS NULL AND p.esito = 'dichiarato'::text AND NOT (EXISTS ( SELECT 1
                           FROM banca_verifiche_documentali v
                             JOIN banca_collegamenti b ON b.id = v.collegamento_id
                          WHERE v.dichiarazione_sovrapposta_id = p.id AND b.annullato_il IS NULL AND b.fattura_id = p.fattura_id AND b.importo = (- p.importo)))), 0::numeric) AS dichiarato,
            COALESCE(( SELECT sum(c.importo) AS sum
                   FROM fatture_compensate c
                  WHERE c.fattura_id = f.id AND c.valido), 0::numeric) AS compensato,
            COALESCE(( SELECT sum(cp.importo) AS sum
                   FROM pagamenti_carte_personali cp
                  WHERE cp.fattura_id = f.id AND cp.annullato_il IS NULL), 0::numeric) AS carte_personali
           FROM fatture f
             JOIN soggetti s ON s.id = f.soggetto_id
          WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-01-01'::date AND NOT COALESCE(f.nota_credito, false)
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
                CASE
                    WHEN esatta.chiave IS NOT NULL THEN esatta.metodo
                    ELSE canonica.metodo
                END AS metodo,
                CASE
                    WHEN esatta.chiave IS NOT NULL THEN esatta.metodo_valido_dal
                    ELSE canonica.metodo_valido_dal
                END AS metodo_valido_dal
           FROM f
             LEFT JOIN fornitori_anagrafica esatta ON esatta.soggetto_id = f.soggetto_id
             LEFT JOIN LATERAL ( SELECT min(a.metodo) AS metodo,
                    min(a.metodo_valido_dal) AS metodo_valido_dal
                   FROM fornitori_anagrafica a
                  WHERE esatta.chiave IS NULL AND NULLIF(f.partita_iva, ''::text) = a.partita_iva
                 HAVING count(*) = 1 AND bool_and(COALESCE(NULLIF(f.codice_fiscale, ''::text) = NULLIF(a.codice_fiscale, ''::text), false))) canonica ON true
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
            WHEN collegato >= (dovuto - 0.005) THEN 'pagata_in_banca'::text
            WHEN (collegato + dichiarato) >= (dovuto - 0.005) AND dichiarato > 0::numeric THEN 'pagata_dichiarata'::text
            WHEN compensato > 0::numeric AND (collegato + dichiarato + compensato) >= (dovuto - 0.005) THEN 'compensata_nota_credito'::text
            WHEN carte_personali > 0::numeric AND (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.005) THEN 'pagata_carta_personale'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.105) AND (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_differenza_minima'::text
            WHEN EXISTS (SELECT 1 FROM public.collegamenti dist WHERE dist.da_tipo='fattura' AND dist.da_id=x.id::text AND dist.a_tipo='documento' AND dist.relazione='inclusa nella distinta cumulativa') AND EXISTS (SELECT 1 FROM public.collegamenti prova WHERE prova.da_tipo='fattura' AND prova.da_id=x.id::text AND prova.a_tipo='documento' AND prova.relazione='conferma documentale del saldo cumulativo') THEN 'saldo_cumulativo_documentato'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_in_parte'::text
            WHEN (EXISTS ( SELECT 1
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = x.id AND ca.origine_app = 'dichiarato dal titolare'::text)) THEN 'pagata_contanti'::text
            WHEN metodo = 'non si paga'::text THEN 'non_da_pagare'::text
            WHEN (EXISTS ( SELECT 1
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = x.id)) THEN 'storico_pagata_da_verificare'::text
            WHEN metodo = 'cassa'::text THEN 'cassa_da_verificare'::text
            WHEN metodo IS NULL THEN 'senza_metodo'::text
            WHEN metodo = 'misto'::text THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato,
    carte_personali,
    metodo_valido_dal,
    ( SELECT ca.origine_app
           FROM fatture_contanti_app ca
          WHERE ca.fattura_id = x.id) AS origine_pagamento_storico
   FROM x;

create or replace view public.fatture_da_pagare with (security_invoker=true) as
 SELECT id,
    numero,
    data,
    denominazione AS fornitore,
    soggetto_id,
    round(dovuto - collegato - dichiarato - compensato - carte_personali, 2)::numeric(14,2) AS importo,
    CURRENT_DATE - data AS giorni,
    stato,
    metodo,
    origine_pagamento_storico
   FROM fatture_pagamento_controllo c
  WHERE (stato = ANY (ARRAY['saldo_cumulativo_documentato'::text,'storico_pagata_da_verificare'::text, 'banca_da_collegare'::text, 'misto_da_decidere'::text, 'pagata_in_parte'::text, 'senza_metodo'::text, 'cassa_da_verificare'::text])) AND metodo IS DISTINCT FROM 'non si paga'::text AND dovuto > (collegato + dichiarato + compensato + carte_personali);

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
          WHERE c.stato = ANY (ARRAY['saldo_cumulativo_documentato'::text,'storico_pagata_da_verificare'::text, 'banca_da_collegare'::text, 'misto_da_decidere'::text, 'pagata_in_parte'::text, 'senza_metodo'::text, 'cassa_da_verificare'::text])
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
            WHEN r.stato = 'storico_pagata_da_verificare'::text THEN 'storico_pagata_da_verificare'::text
            WHEN prova.documento IS NOT NULL THEN 'quote_da_ripartire'::text
            WHEN r.stato = 'pagata_in_parte'::text THEN 'parziale'::text
            WHEN r.stato = 'cassa_da_verificare'::text THEN 'contanti_da_verificare'::text
            WHEN r.data >= u.ultimo THEN 'recente'::text
            WHEN r.stato = 'banca_da_collegare'::text THEN 'banca_non_trovato'::text
            WHEN r.stato = 'misto_da_decidere'::text THEN 'metodo_misto'::text
            ELSE 'senza_metodo'::text
        END AS classe,
        CASE
            WHEN r.stato = 'storico_pagata_da_verificare'::text THEN ('Il backup indica «pagata». Origine del metodo storico: '::text || COALESCE(( SELECT ca.origine_app
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = r.fattura_id), 'non indicata'::text)) || '. Verificare la prova del pagamento prima di ogni registrazione.'::text
            WHEN r.stato='saldo_cumulativo_documentato' THEN 'Saldo documentato per il gruppo. Riparto individuale fra bonifico e nota di credito ancora aperto. Nessuna nuova uscita. La distinta e la conferma documentale attestano il saldo complessivo.'::text
            WHEN prova.documento IS NOT NULL THEN 'Fattura inclusa nella distinta cumulativa. Verificare le quote.'::text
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
    ( SELECT p.drive_id
           FROM documenti_posizioni p
          WHERE p.documento_id::text = prova.documento
          ORDER BY p.id
         LIMIT 1) AS distinta_drive_id
   FROM r
     CROSS JOIN u
     LEFT JOIN LATERAL ( SELECT c.a_id AS documento
           FROM collegamenti c
          WHERE c.da_tipo = 'fattura'::text AND c.da_id = r.fattura_id::text AND c.a_tipo = 'documento'::text AND c.relazione = 'inclusa nella distinta cumulativa'::text
          ORDER BY c.id
         LIMIT 1) prova ON true;

create or replace view public.fatture_provvisori with (security_invoker=true) as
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
    d.scadenza,
    d.modalita_nome,
    d.classe,
    d.perche,
    x.esito AS decisione,
    x.nota AS decisione_nota,
    x.creato_il AS decisione_il,
    x.utente AS decisione_utente,
        CASE
            WHEN d.stato='saldo_cumulativo_documentato' THEN 'saldo_gruppo'::text
            WHEN d.stato = 'storico_pagata_da_verificare'::text THEN 'storico'::text
            WHEN x.esito = 'dubbio'::text THEN 'dubbio'::text
            WHEN x.esito = 'da_decidere'::text THEN 'da_decidere'::text
            WHEN x.esito = 'attesa_banca'::text THEN 'attesa_banca'::text
            WHEN ass.elenco IS NOT NULL THEN 'attesa_banca'::text
            WHEN d.stato = 'cassa_da_verificare'::text THEN 'cassa'::text
            WHEN d.stato = 'banca_da_collegare'::text THEN 'attesa_banca'::text
            WHEN d.stato = 'pagata_in_parte'::text THEN 'parziale'::text
            ELSE 'da_decidere'::text
        END AS gruppo,
    ass.elenco AS assegni_associati
   FROM fatture_da_collegare_dettaglio d
     LEFT JOIN LATERAL ( SELECT p.esito,
            p.nota,
            p.creato_il,
            p.utente
           FROM provvisori_decisioni p
          WHERE p.fattura_id = d.fattura_id AND p.annullato_il IS NULL
          ORDER BY p.id DESC
         LIMIT 1) x ON true
     LEFT JOIN LATERAL ( SELECT string_agg(((a.numero || ' ('::text) || replace(af.importo::text, '.'::text, ','::text)) || ' €)'::text, ', '::text ORDER BY a.numero) AS elenco
           FROM assegni_fatture af
             JOIN assegni a ON a.id = af.assegno_id
          WHERE af.fattura_id = d.fattura_id AND (a.stato_ciclo <> ALL (ARRAY['annullato'::text, 'stornato'::text, 'respinto'::text, 'sostituito'::text]))) ass ON true;

create or replace view public.fatture_assegni_proposti with (security_invoker=true) as
 SELECT p.fattura_id,
    r.id AS assegno_id,
    r.numero AS assegno_numero,
    r.stato_ciclo,
    r.data_emissione,
    r.beneficiario,
    r.importo,
    round(r.importo - COALESCE(r.quota_assegnata, 0::numeric), 2) AS libero,
    round(LEAST(r.importo - COALESCE(r.quota_assegnata, 0::numeric), p.resta), 2) AS quota_proposta,
        CASE
            WHEN (r.soggetto_id = p.soggetto_id OR r.soggetto_id IS NULL AND r.beneficiario IS NOT NULL AND chiave_nome(r.beneficiario) = chiave_nome(p.denominazione)) AND abs(r.importo - COALESCE(r.quota_assegnata, 0::numeric) - p.resta) < 0.02 THEN 'stesso fornitore e stesso importo'::text
            WHEN r.soggetto_id = p.soggetto_id OR r.soggetto_id IS NULL AND r.beneficiario IS NOT NULL AND chiave_nome(r.beneficiario) = chiave_nome(p.denominazione) THEN 'stesso fornitore'::text
            ELSE 'stesso importo'::text
        END AS perche,
    r.stato_bancario,
    r.foto_presente
   FROM fatture_provvisori p
     JOIN assegni_registro r ON r.importo IS NOT NULL AND (r.stato_ciclo <> ALL (ARRAY['annullato'::text, 'stornato'::text, 'respinto'::text, 'sostituito'::text, 'archiviato'::text, 'disponibile'::text])) AND (r.importo - COALESCE(r.quota_assegnata, 0::numeric)) > 0.005 AND NOT (p.fattura_id = ANY (COALESCE(r.fatture_ids, '{}'::uuid[]))) AND (r.soggetto_id = p.soggetto_id OR r.soggetto_id IS NULL AND r.beneficiario IS NOT NULL AND chiave_nome(r.beneficiario) = chiave_nome(p.denominazione) OR abs(r.importo - COALESCE(r.quota_assegnata, 0::numeric) - p.resta) < 0.02) where p.gruppo not in ('saldo_gruppo','storico');

CREATE OR REPLACE FUNCTION public.provvisorio_conferma_cassa(p_fattura uuid, p_data date, p_importo numeric, p_motivo text DEFAULT NULL::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_f record; v_resta numeric; v_stato text; v_metodo text; v_id bigint;
  v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select f.id, f.data, f.numero into v_f from public.fatture f where f.id = p_fattura and f.verso = 'ricevuta' for update;
  if not found then raise exception 'Fattura ricevuta non trovata'; end if;
  select round(c.dovuto - c.collegato - c.dichiarato - c.compensato - c.carte_personali, 2), c.stato, c.metodo into v_resta, v_stato, v_metodo from public.fatture_pagamento_controllo c where c.id = p_fattura;
  if v_stato='saldo_cumulativo_documentato' then raise exception 'Il saldo del gruppo è documentato. Ripartire le quote esistenti senza registrare una nuova uscita'; end if;
  if v_stato='storico_pagata_da_verificare' then raise exception 'Il backup indica già pagata: verificare la prova senza registrare un secondo pagamento'; end if;
  if v_metodo = 'non si paga' or v_stato is null or v_stato in ('pagata_differenza_minima', 'pagata_in_banca', 'pagata_dichiarata', 'pagata_contanti', 'pagata_carta_personale', 'compensata_nota_credito', 'non_da_pagare') then
    raise exception 'Questa fattura non ha più nulla da pagare o non è da pagare';
  end if;
  if v_metodo is null then raise exception 'Imposta il metodo nella scheda del fornitore prima di confermare il pagamento'; end if;
  if v_metodo = 'banca' then raise exception 'Il fornitore è banca: collega il movimento oppure verifica il metodo nella scheda'; end if;
  if p_importo is null or p_importo <= 0 then raise exception 'Importo non valido'; end if;
  if p_importo > v_resta + 0.005 then raise exception 'L''importo supera quanto resta da pagare (% €)', v_resta; end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > v_oggi then raise exception 'La data deve essere dal 01/01/2026 a oggi'; end if;
  if p_data < v_f.data then raise exception 'Il pagamento non può essere prima della data della fattura'; end if;
  if p_data <> v_oggi and length(trim(coalesce(p_motivo, ''))) < 5 then raise exception 'La data è diversa da oggi: scrivi il motivo'; end if;
  insert into public.prima_nota (registro, data, importo, fattura_id, metodo, esito, nota, fonte, categoria)
  values ('cassa', p_data, -round(p_importo, 2), p_fattura, 'contanti', 'dichiarato',
          'pagata in contanti: conferma del titolare dal Provvisori' || coalesce(' · ' || nullif(trim(p_motivo), ''), ''),
          'conferma dal Provvisori (titolare)', 'Fatture')
  returning id into v_id;
  update public.provvisori_decisioni set annullato_il = now(), annullato_motivo = 'sostituita dalla conferma in cassa' where fattura_id = p_fattura and annullato_il is null;
  return v_id;
end $function$
;

CREATE OR REPLACE FUNCTION public.banca_candidati(p_movimento bigint)
 RETURNS TABLE(fattura_id uuid, numero text, data date, importo numeric, numero_in_causale boolean, nome_in_causale boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  where not exists (select 1 from public.fatture_pagamento_controllo c where c.id=f.id and c.stato in ('saldo_cumulativo_documentato','storico_pagata_da_verificare'))
    and m.id = p_movimento
    and m.data_contabile >= date '2026-01-01'
    and ((select auth.uid()) is null or (select public.ammesso()))
    and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null)
    and not exists (
      select 1 from public.fornitori_anagrafica a
       where a.soggetto_id = f.soggetto_id
         and (a.metodo = 'non si paga' or (f.verso = 'ricevuta' and a.metodo = 'cassa'))
    )
$function$
;
