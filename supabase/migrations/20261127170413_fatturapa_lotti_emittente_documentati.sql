-- Conserva l'emittente e i lotti documentati nella riga originale FatturaPA.
SET LOCAL search_path TO public, pg_catalog;

ALTER TABLE public.fatture ADD COLUMN denominazione_fornitore_xml text;
ALTER TABLE public.fatture_righe ADD COLUMN lotti_xml jsonb NOT NULL DEFAULT '[]'::jsonb;

CREATE FUNCTION public.fattura_lotti_da_xml(p_linea xml)
RETURNS jsonb
LANGUAGE sql IMMUTABLE PARALLEL SAFE
SET search_path TO ''
AS $funzione$
  WITH riferimenti AS (
    SELECT ord, upper(regexp_replace(btrim(tipo), '\s+', ' ', 'g')) AS tipo,
      nullif(btrim(testo), '') AS testo, data, numero
    FROM xmltable(('/*/' || public.xp('AltriDatiGestionali')) PASSING p_linea COLUMNS
      ord FOR ORDINALITY,
      tipo text PATH (public.xp('TipoDato')),
      testo text PATH (public.xp('RiferimentoTesto')),
      data text PATH (public.xp('RiferimentoData')),
      numero text PATH (public.xp('RiferimentoNumero')))
  ), codici AS (
    SELECT ord, tipo, testo, data, numero,
      CASE
        WHEN tipo IN ('LOTTO', 'ASWLOTTSCA') THEN testo
        WHEN tipo = 'DATI LOTTO' THEN nullif(btrim(regexp_replace(
          (regexp_match(testo, '^Id\s*:\s*(.+)$', 'i'))[1],
          '\s+-\s*(Scadenza|Qtà|Qta|Quantità)\s*:.*$', '', 'i'
        )), '')
      END AS codice
    FROM riferimenti
  )
  SELECT coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
    'codice', codice, 'tipo', tipo, 'riferimento_data', data,
    'riferimento_numero', numero, 'riferimento_testo', testo
  )) ORDER BY ord), '[]'::jsonb)
  FROM codici
  WHERE codice IS NOT NULL
$funzione$;

COMMENT ON COLUMN public.fatture.denominazione_fornitore_xml IS
  'Denominazione del CedentePrestatore letta nell''originale della fattura ricevuta.';
COMMENT ON COLUMN public.fatture_righe.lotti_xml IS
  'Riferimenti di lotto espliciti dell''XML, associati al NumeroLinea e conservati in ordine.';

-- Usato dal caricatore alla rilettura di un originale già registrato.
CREATE FUNCTION public.aggiorna_lotti_fattura_originale(p_documento uuid, p_xml xml)
RETURNS jsonb
LANGUAGE sql VOLATILE
SET search_path TO ''
AS $funzione$
  WITH emittente AS (
    SELECT upper(coalesce(nullif(btrim(paese), ''), 'IT')) AS paese,
      nullif(btrim(piva), '') AS piva, nullif(btrim(cf), '') AS cf,
      coalesce(nullif(btrim(denominazione), ''), nullif(btrim(concat_ws(' ', nome, cognome)), '')) AS denominazione
    FROM xmltable(('/' || public.xp('FatturaElettronica/FatturaElettronicaHeader/CedentePrestatore/DatiAnagrafici'))
      PASSING p_xml COLUMNS
      paese text PATH (public.xp('IdFiscaleIVA/IdPaese')),
      piva text PATH (public.xp('IdFiscaleIVA/IdCodice')),
      cf text PATH (public.xp('CodiceFiscale')),
      denominazione text PATH (public.xp('Anagrafica/Denominazione')),
      nome text PATH (public.xp('Anagrafica/Nome')),
      cognome text PATH (public.xp('Anagrafica/Cognome')))
  ), corpi AS MATERIALIZED (
    SELECT f.id, e.denominazione, b.corpo
    FROM xmltable(('/' || public.xp('FatturaElettronica/FatturaElettronicaBody')) PASSING p_xml COLUMNS
      ord FOR ORDINALITY,
      corpo xml PATH '.',
      numero text PATH (public.xp('DatiGenerali/DatiGeneraliDocumento/Numero')),
      data text PATH (public.xp('DatiGenerali/DatiGeneraliDocumento/Data'))) b
    JOIN public.fatture f ON f.documento_id = p_documento AND f.verso = 'ricevuta'
      AND f.indice_corpo = b.ord AND f.numero = btrim(b.numero)
      AND to_char(f.data, 'YYYY-MM-DD') = left(btrim(b.data), 10)
    JOIN public.soggetti s ON s.id = f.soggetto_id
    JOIN emittente e ON (e.piva IS NOT NULL AND s.paese = e.paese AND s.partita_iva = e.piva)
      OR (e.piva IS NULL AND s.partita_iva IS NULL AND s.codice_fiscale = e.cf)
  ), nomi_aggiornati AS (
    UPDATE public.fatture f
    SET denominazione_fornitore_xml = c.denominazione
    FROM corpi c
    WHERE f.id = c.id AND c.denominazione IS NOT NULL
      AND f.denominazione_fornitore_xml IS DISTINCT FROM c.denominazione
    RETURNING f.id
  ), lotti_riga AS MATERIALIZED (
    SELECT c.id AS fattura_id, coalesce(public.num(x.nl)::int, x.ord::int) AS numero_linea,
      public.fattura_lotti_da_xml(x.linea) AS lotti
    FROM corpi c
    CROSS JOIN LATERAL xmltable(('/*/' || public.xp('DatiBeniServizi/DettaglioLinee')) PASSING c.corpo COLUMNS
      ord FOR ORDINALITY, linea xml PATH '.', nl text PATH (public.xp('NumeroLinea'))) x
  ), righe_aggiornate AS (
    UPDATE public.fatture_righe fr
    SET lotti_xml = lr.lotti
    FROM lotti_riga lr
    WHERE fr.fattura_id = lr.fattura_id AND fr.numero_linea = lr.numero_linea
      AND lr.lotti <> '[]'::jsonb AND fr.lotti_xml IS DISTINCT FROM lr.lotti
    RETURNING fr.id
  )
  SELECT jsonb_build_object(
    'fatture_corrispondenti', (SELECT count(*) FROM corpi),
    'denominazioni_aggiornate', (SELECT count(*) FROM nomi_aggiornati),
    'righe_aggiornate', (SELECT count(*) FROM righe_aggiornate)
  )
$funzione$;

REVOKE ALL ON FUNCTION public.aggiorna_lotti_fattura_originale(uuid, xml) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.aggiorna_lotti_fattura_originale(uuid, xml) TO service_role;

CREATE FUNCTION public.lotto_fornitore_da_riga(p_lotti jsonb, p_descrizione text)
RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE
SET search_path TO ''
AS $funzione$
  SELECT coalesce(string_agg(codice, ' · ' ORDER BY posizione), public.lotti_codice_fornitore(p_descrizione))
  FROM (
    SELECT elemento ->> 'codice' AS codice, min(ordine) AS posizione
    FROM jsonb_array_elements(p_lotti) WITH ORDINALITY AS l(elemento, ordine)
    WHERE nullif(elemento ->> 'codice', '') IS NOT NULL
    GROUP BY elemento ->> 'codice'
  ) distinti
$funzione$;

CREATE OR REPLACE FUNCTION public.carica_fattura_xml(p_nome text, p_base64 text, p_drive_id text DEFAULT NULL::text, p_percorso text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_bytes bytea := decode(p_base64, 'base64');
  v_sha text := encode(sha256(v_bytes), 'hex');
  v_md5 text := md5(v_bytes);
  v_txt text; v_doc xml; v_docid uuid; v_soc text;
  h record; b record; v_verso text; v_sogg uuid; v_fid uuid;
  v_paese text; v_piva text; v_cf text; v_den text; v_ind text; v_cap text; v_com text; v_prov text;
  v_imponibile numeric; v_imposta numeric; v_ritenuta numeric; v_totale numeric;
  v_n int := 0; v_esito text; v_motivo text;
begin
  -- Serializza i tentativi sul medesimo originale. Tutti i riferimenti conservano lo stesso ID.
  perform pg_advisory_xact_lock(hashtextextended(v_sha, 0));
  select id, esito_lettura into v_docid, v_esito from public.documenti where sha256=v_sha for update;
  if found and v_esito <> 'errore' then
    if p_drive_id is not null then
      insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
      values (v_docid, p_drive_id, p_percorso, v_md5) on conflict (drive_id) do nothing;
    end if;
    if v_esito = 'letto' and exists (
      select 1 from public.fatture where documento_id = v_docid and verso = 'ricevuta'
    ) then
      v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
      perform public.aggiorna_lotti_fattura_originale(v_docid, xmlparse(document v_txt));
    end if;
    return jsonb_build_object('esito', 'gia_presente', 'documento_id', v_docid, 'sha256', v_sha);
  end if;

  select valore into strict v_soc from public.impostazioni where chiave = 'partita_iva_societa';

  begin
    if substring(v_bytes from 1 for 4)=decode('504b0304','hex') then
      raise exception 'SCARTO:contenitore ZIP, da leggere con il lettore del formato originale';
    end if;
    v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
    if left(v_txt, 1) <> '<' then
      raise exception 'SCARTO:non è un XML leggibile (file firmato o altro formato)';
    end if;
    v_doc := xmlparse(document v_txt);
    if (xpath('local-name(/*)', v_doc))[1]::text <> 'FatturaElettronica' then
      raise exception 'SCARTO:XML che non è una fattura elettronica (tipo: %)', left((xpath('local-name(/*)', v_doc))[1]::text, 60);
    end if;

    select * into strict h from xmltable(
      ('/' || public.xp('FatturaElettronica/FatturaElettronicaHeader')) passing v_doc columns
      ced_paese text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdPaese')),
      ced_piva  text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdCodice')),
      ced_cf    text path (public.xp('CedentePrestatore/DatiAnagrafici/CodiceFiscale')),
      ced_den   text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Denominazione')),
      ced_nome  text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Nome')),
      ced_cogn  text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Cognome')),
      ced_ind   text path (public.xp('CedentePrestatore/Sede/Indirizzo')),
      ced_cap   text path (public.xp('CedentePrestatore/Sede/CAP')),
      ced_com   text path (public.xp('CedentePrestatore/Sede/Comune')),
      ced_prov  text path (public.xp('CedentePrestatore/Sede/Provincia')),
      ces_paese text path (public.xp('CessionarioCommittente/DatiAnagrafici/IdFiscaleIVA/IdPaese')),
      ces_piva  text path (public.xp('CessionarioCommittente/DatiAnagrafici/IdFiscaleIVA/IdCodice')),
      ces_cf    text path (public.xp('CessionarioCommittente/DatiAnagrafici/CodiceFiscale')),
      ces_den   text path (public.xp('CessionarioCommittente/DatiAnagrafici/Anagrafica/Denominazione')),
      ces_nome  text path (public.xp('CessionarioCommittente/DatiAnagrafici/Anagrafica/Nome')),
      ces_cogn  text path (public.xp('CessionarioCommittente/DatiAnagrafici/Anagrafica/Cognome')),
      ces_ind   text path (public.xp('CessionarioCommittente/Sede/Indirizzo')),
      ces_cap   text path (public.xp('CessionarioCommittente/Sede/CAP')),
      ces_com   text path (public.xp('CessionarioCommittente/Sede/Comune')),
      ces_prov  text path (public.xp('CessionarioCommittente/Sede/Provincia'))
    );

    if btrim(coalesce(h.ced_piva, '')) = v_soc or btrim(coalesce(h.ced_cf, '')) = v_soc then
      v_verso := 'emessa';
      v_paese := h.ces_paese; v_piva := h.ces_piva; v_cf := h.ces_cf;
      v_den := coalesce(h.ces_den, nullif(btrim(concat_ws(' ', h.ces_nome, h.ces_cogn)), ''));
      v_ind := h.ces_ind; v_cap := h.ces_cap; v_com := h.ces_com; v_prov := h.ces_prov;
    elsif btrim(coalesce(h.ces_piva, '')) = v_soc or btrim(coalesce(h.ces_cf, '')) = v_soc then
      v_verso := 'ricevuta';
      v_paese := h.ced_paese; v_piva := h.ced_piva; v_cf := h.ced_cf;
      v_den := coalesce(h.ced_den, nullif(btrim(concat_ws(' ', h.ced_nome, h.ced_cogn)), ''));
      v_ind := h.ced_ind; v_cap := h.ced_cap; v_com := h.ced_com; v_prov := h.ced_prov;
    else
      raise exception 'SCARTO:fattura non intestata alla società né emessa dalla società';
    end if;

    v_paese := upper(coalesce(nullif(btrim(v_paese), ''), 'IT'));
    v_piva := nullif(btrim(v_piva), ''); v_cf := nullif(btrim(v_cf), '');
    if v_piva is null and v_cf is null then
      raise exception 'SCARTO:controparte senza partita IVA né codice fiscale';
    end if;
    if v_den is null then
      raise exception 'SCARTO:controparte senza denominazione';
    end if;

    if v_piva is not null then
      select id into v_sogg from public.soggetti where paese = v_paese and partita_iva = v_piva;
    else
      select id into v_sogg from public.soggetti where partita_iva is null and codice_fiscale = v_cf;
    end if;
    if v_sogg is null then
      insert into public.soggetti(paese, partita_iva, codice_fiscale, denominazione, indirizzo, cap, comune, provincia)
      values (v_paese, v_piva, v_cf, btrim(v_den), v_ind, v_cap, v_com, v_prov) returning id into v_sogg;
    end if;

    insert into public.documenti(sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura)
    values (v_sha, 'fattura_xml', p_nome, 'application/xml', length(v_bytes), now(), 'letto')
    on conflict (sha256) do update set tipo=excluded.tipo, mime=excluded.mime, letto_il=excluded.letto_il,
      esito_lettura=excluded.esito_lettura, motivo=null
    returning id into v_docid;

    for b in
      select * from xmltable(
        ('/' || public.xp('FatturaElettronica/FatturaElettronicaBody')) passing v_doc columns
        ord for ordinality,
        corpo xml path '.',
        tipo text path (public.xp('DatiGenerali/DatiGeneraliDocumento/TipoDocumento')),
        divisa text path (public.xp('DatiGenerali/DatiGeneraliDocumento/Divisa')),
        data text path (public.xp('DatiGenerali/DatiGeneraliDocumento/Data')),
        numero text path (public.xp('DatiGenerali/DatiGeneraliDocumento/Numero')),
        totale text path (public.xp('DatiGenerali/DatiGeneraliDocumento/ImportoTotaleDocumento')),
        bollo text path (public.xp('DatiGenerali/DatiGeneraliDocumento/DatiBollo/ImportoBollo')),
        causale text path (public.xp('DatiGenerali/DatiGeneraliDocumento/Causale') || '[1]')
      )
    loop
      select sum(public.num(imp)), sum(public.num(iva)) into v_imponibile, v_imposta
      from xmltable(('/*/' || public.xp('DatiBeniServizi/DatiRiepilogo')) passing b.corpo columns
        imp text path (public.xp('ImponibileImporto')), iva text path (public.xp('Imposta')));
      select sum(public.num(r)) into v_ritenuta
      from xmltable(('/*/' || public.xp('DatiGenerali/DatiGeneraliDocumento/DatiRitenuta')) passing b.corpo columns
        r text path (public.xp('ImportoRitenuta')));
      v_totale := public.num(b.totale);

      insert into public.fatture(documento_id, indice_corpo, verso, soggetto_id, tipo_documento, nota_credito,
        numero, data, divisa, imponibile, imposta, totale, ritenuta, netto_da_pagare, bollo, causale,
        denominazione_fornitore_xml)
      values (v_docid, b.ord, v_verso, v_sogg, btrim(b.tipo), btrim(b.tipo) in ('TD04', 'TD08'),
        btrim(b.numero), left(btrim(b.data), 10)::date, coalesce(nullif(btrim(b.divisa), ''), 'EUR'),
        v_imponibile, v_imposta, v_totale, v_ritenuta,
        case when v_totale is null then null else v_totale - coalesce(v_ritenuta, 0) end,
        public.num(b.bollo), b.causale, case when v_verso = 'ricevuta' then btrim(v_den) end)
      returning id into v_fid;

      insert into public.fatture_righe(fattura_id, numero_linea, descrizione, quantita, unita_misura,
        prezzo_unitario, prezzo_totale, aliquota_iva, natura, codici_articolo, lotti_xml)
      select v_fid, coalesce(public.num(x.nl)::int, x.ord::int), public.ripara_mojibake(public.descrizione_decodificata(x.des)), public.num(x.q), x.um,
             public.num(x.pu), public.num(x.pt), public.num(x.al), x.nat,
             coalesce((select jsonb_agg(jsonb_build_object('tipo', btrim(c.tipo), 'valore', btrim(c.valore)) order by c.ord)
                       from xmltable(('/*/' || public.xp('CodiceArticolo')) passing x.linea columns
                         ord for ordinality, tipo text path (public.xp('CodiceTipo')),
                         valore text path (public.xp('CodiceValore'))) c
                      where nullif(btrim(c.valore), '') is not null), '[]'::jsonb),
             case when v_verso = 'ricevuta' then public.fattura_lotti_da_xml(x.linea) else '[]'::jsonb end
      from xmltable(('/*/' || public.xp('DatiBeniServizi/DettaglioLinee')) passing b.corpo columns
        ord for ordinality,
        linea xml path '.', nl text path (public.xp('NumeroLinea')), des text path (public.xp('Descrizione')),
        q text path (public.xp('Quantita')), um text path (public.xp('UnitaMisura')),
        pu text path (public.xp('PrezzoUnitario')), pt text path (public.xp('PrezzoTotale')),
        al text path (public.xp('AliquotaIVA')), nat text path (public.xp('Natura'))) x;

      insert into public.fatture_iva(fattura_id, aliquota_iva, natura, imponibile, imposta, esigibilita)
      select v_fid, coalesce(public.num(x.al), 0), x.nat, public.num(x.imp), public.num(x.iva), x.es
      from xmltable(('/*/' || public.xp('DatiBeniServizi/DatiRiepilogo')) passing b.corpo columns
        al text path (public.xp('AliquotaIVA')), nat text path (public.xp('Natura')),
        imp text path (public.xp('ImponibileImporto')), iva text path (public.xp('Imposta')),
        es text path (public.xp('EsigibilitaIVA'))) x;

      insert into public.fatture_scadenze(fattura_id, modalita, scadenza, importo, iban)
      select v_fid, null, left(nullif(btrim(x.sc), ''), 10)::date, public.num(x.imp),
             nullif(btrim(x.iban), '')
      from xmltable(('/*/' || public.xp('DatiPagamento/DettaglioPagamento')) passing b.corpo columns
        sc text path (public.xp('DataScadenzaPagamento')),
        imp text path (public.xp('ImportoPagamento')), iban text path (public.xp('IBAN'))) x;

      v_n := v_n + 1;
    end loop;

    if v_n = 0 then
      raise exception 'SCARTO:fattura senza corpo';
    end if;
    v_esito := 'letto';
  exception
    when unique_violation then
      v_esito := 'scartato'; v_motivo := 'stessa fattura già presente, letta da un altro file';
    when others then
      if sqlerrm like 'SCARTO:%' then
        v_esito := 'conservato'; v_motivo := substr(sqlerrm, 8);
      else
        v_esito := 'errore'; v_motivo := sqlstate || ' ' || sqlerrm;
      end if;
  end;

  if v_esito <> 'letto' then
    insert into public.documenti(sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo)
    values (v_sha, case when v_motivo like 'XML che non è una fattura elettronica (tipo: DatiCorrispettivi)%' then 'corrispettivo_xml' else 'da_classificare' end,
            p_nome, case when substring(v_bytes from 1 for 4)=decode('504b0304','hex') then 'application/zip' else 'application/xml' end,
            length(v_bytes), now(), v_esito, v_motivo)
    on conflict (sha256) do update set tipo=excluded.tipo, mime=excluded.mime, letto_il=excluded.letto_il,
      esito_lettura=excluded.esito_lettura, motivo=excluded.motivo
    returning id into v_docid;
    v_n := 0;
    if v_txt is not null then perform public.registra_testo(v_docid, v_txt, null); end if;
    if v_motivo like 'XML che non è una fattura elettronica (tipo: DatiCorrispettivi)%' then
      v_esito := public.carica_corrispettivo(v_docid);
      select motivo into v_motivo from public.documenti where id = v_docid;
    end if;
  end if;

  if p_drive_id is not null then
    insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
    values (v_docid, p_drive_id, p_percorso, v_md5) on conflict (drive_id) do nothing;
  end if;

  begin perform public.fornitore_contatti_da_xml(p_base64); exception when others then null; end;

  return jsonb_build_object('esito', v_esito, 'motivo', v_motivo, 'documento_id', v_docid,
                            'sha256', v_sha, 'md5', v_md5, 'fatture', v_n);
end
$function$;

CREATE OR REPLACE VIEW public.magazzino_lotti WITH (security_invoker = true) AS
SELECT fr.id AS riga_id,
    f.id AS fattura_id,
    f.numero,
    f.data AS data_fattura,
    s.id AS soggetto_id,
    coalesce(f.denominazione_fornitore_xml, s.denominazione) AS fornitore,
    btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione,
    nn.id AS nome_nostro_id,
    nn.nome AS nome_nostro,
    public.lotto_fornitore_da_riga(fr.lotti_xml, fr.descrizione) AS lotto_fornitore,
    (((f.numero || ' · '::text) || to_char(f.data::timestamp with time zone, 'DD/MM/YYYY'::text)) || ' · '::text) || coalesce(f.denominazione_fornitore_xml, s.denominazione) AS lotto,
    fr.quantita AS carico,
    e.u AS unita,
    COALESCE(m.scaricato, 0::numeric) AS scaricato,
    fr.quantita - COALESCE(m.scaricato, 0::numeric) AS giacenza,
    (lotto_base_documentata(fr.descrizione, e.u, 'pezzi'::text,
        CASE
            WHEN af.stato_conversione = 'documentata'::text AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita))
            ELSE NULL::jsonb
        END) ->> 'base'::text)::numeric AS pezzi_per_unita,
    (fr.quantita - COALESCE(m.scaricato, 0::numeric)) * ((lotto_base_documentata(fr.descrizione, e.u, 'pezzi'::text,
        CASE
            WHEN af.stato_conversione = 'documentata'::text AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita))
            ELSE NULL::jsonb
        END) ->> 'base'::text)::numeric) AS pezzi_giacenza,
        CASE
            WHEN af.stato_conversione = 'documentata'::text AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita))
            ELSE NULL::jsonb
        END AS conversione_documentata
   FROM fatture_righe fr
     CROSS JOIN LATERAL ( SELECT unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) AS u) e
     JOIN fatture f ON f.id = fr.fattura_id
     JOIN soggetti s ON s.id = f.soggetto_id
     JOIN lotti_fornitori lf ON lf.soggetto_id = f.soggetto_id AND lf.stato = 'merce'::text
     LEFT JOIN fornitori_anagrafica fa ON fa.soggetto_id = f.soggetto_id
     LEFT JOIN articoli_fornitore af ON af.soggetto_id = f.soggetto_id AND af.chiave = lotti_chiave(fr.descrizione)
     LEFT JOIN nomi_nostri nn ON nn.id = af.nome_nostro_id
     LEFT JOIN ( SELECT magazzino_movimenti.riga_id,
            sum(
                CASE
                    WHEN magazzino_movimenti.tipo = 'storno'::text THEN - magazzino_movimenti.quantita
                    ELSE magazzino_movimenti.quantita
                END) AS scaricato
           FROM magazzino_movimenti
          GROUP BY magazzino_movimenti.riga_id) m ON m.riga_id = fr.id
  WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-09-01'::date AND NOT COALESCE(f.nota_credito, false) AND COALESCE(fr.prezzo_totale, 0::numeric) <> 0::numeric AND COALESCE(fr.quantita, 0::numeric) > 0::numeric AND COALESCE(af.stato, 'da_associare'::text) <> 'escluso'::text AND COALESCE(fa.escluso_magazzino, false) = false;

CREATE OR REPLACE VIEW public.produzioni_origini WITH (security_invoker = true) AS
SELECT m.produzione_id,
    p.lotto_codice,
    p.data_produzione,
    p.stato,
    r.nome AS ricetta,
    m.riga_id,
    f.numero AS fattura,
    f.data AS data_fattura,
    coalesce(f.denominazione_fornitore_xml, s.denominazione) AS fornitore,
    btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione,
    public.lotto_fornitore_da_riga(fr.lotti_xml, fr.descrizione) AS lotto_fornitore,
    sum(
        CASE
            WHEN m.tipo = 'storno'::text THEN - m.quantita
            ELSE m.quantita
        END) AS quantita,
    max(m.unita) AS unita
   FROM magazzino_movimenti m
     JOIN produzioni p ON p.id = m.produzione_id
     JOIN ricette r ON r.id = p.ricetta_id
     JOIN fatture_righe fr ON fr.id = m.riga_id
     JOIN fatture f ON f.id = fr.fattura_id
     JOIN soggetti s ON s.id = f.soggetto_id
  WHERE m.produzione_id IS NOT NULL
  GROUP BY m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome, m.riga_id, f.numero, f.data, s.denominazione, f.denominazione_fornitore_xml, fr.descrizione, fr.lotti_xml;


-- Qualifica i formati e il fallback durante l'applicazione della migrazione.
DO $test$
DECLARE
  v_lotti jsonb := public.fattura_lotti_da_xml(xmlparse(document $xml$
    <r:DettaglioLinee xmlns:r="urn:prova">
      <r:CodiceArticolo><r:CodiceTipo>MPN</r:CodiceTipo><r:CodiceValore>L</r:CodiceValore></r:CodiceArticolo>
      <r:AltriDatiGestionali><r:TipoDato>LOTTO</r:TipoDato><r:RiferimentoTesto>AA 001 B</r:RiferimentoTesto></r:AltriDatiGestionali>
      <r:AltriDatiGestionali><r:TipoDato>AswLottSca</r:TipoDato><r:RiferimentoTesto>07/26</r:RiferimentoTesto><r:RiferimentoData>2028-07-31</r:RiferimentoData></r:AltriDatiGestionali>
      <r:AltriDatiGestionali><r:TipoDato>DATI LOTTO</r:TipoDato><r:RiferimentoTesto>Id: 083X-91 - Scadenza: 01/05/2028 - Qtà: 5</r:RiferimentoTesto></r:AltriDatiGestionali>
      <r:AltriDatiGestionali><r:TipoDato>DATI LOTTO</r:TipoDato><r:RiferimentoTesto>Id: 084 - Qtà: 1</r:RiferimentoTesto></r:AltriDatiGestionali>
      <r:AltriDatiGestionali><r:TipoDato>AswTRiga</r:TipoDato><r:RiferimentoTesto>9901</r:RiferimentoTesto></r:AltriDatiGestionali>
    </r:DettaglioLinee>
    $xml$));
BEGIN
  IF jsonb_array_length(v_lotti) <> 4
    OR public.lotto_fornitore_da_riga(v_lotti, 'Esempio') IS DISTINCT FROM 'AA 001 B · 07/26 · 083X-91 · 084'
    OR v_lotti -> 1 ->> 'riferimento_data' IS DISTINCT FROM '2028-07-31'
    OR public.lotto_fornitore_da_riga('[]'::jsonb, 'Esempio') IS NOT NULL THEN
    RAISE EXCEPTION 'Estrazione dei lotti FatturaPA non valida: %', v_lotti;
  END IF;
END
$test$;
