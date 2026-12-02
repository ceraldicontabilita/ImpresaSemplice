-- Conserva ogni riga e il suo numero nell'XML, anche quando il tracciato lo ripete.
-- Mantiene il numero interno già usato per la prima occorrenza. Le successive
-- prendono un numero oltre il massimo del corpo, sempre nella stessa posizione.
alter table public.fatture_righe add column if not exists numero_linea_xml text;

create or replace function public.fattura_righe_numerate(p_corpo xml)
returns table (numero_linea integer, numero_linea_xml text, linea xml)
language sql
immutable
set search_path to ''
as $funzione$
  with lette as (
    select x.ord, x.linea, x.nl,
           coalesce(public.num(x.nl)::integer, x.ord::integer) as numero
    from xmltable(('/*/' || public.xp('DatiBeniServizi/DettaglioLinee')) passing p_corpo
      columns ord for ordinality, linea xml path '.', nl text path (public.xp('NumeroLinea'))) x
  ), numerate as (
    select *,
           row_number() over (partition by numero order by ord) as occorrenza,
           max(greatest(numero, 0)) over () as massimo
    from lette
  )
  select case when occorrenza = 1 then numero else (massimo + ord)::integer end,
         nullif(btrim(nl), ''), linea
  from numerate
  order by ord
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
  v_anno jsonb; v_scartate int := 0;
  v_vincolo text;
begin
  -- Verifica la data per corpo prima di registrare il documento o rileggere un duplicato.
  begin
    v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
    if left(v_txt, 1) = '<' then v_doc := xmlparse(document v_txt); end if;
  exception when data_exception then
    v_doc := null;
  end;
  if v_doc is not null and (xpath('local-name(/*)', v_doc))[1]::text = 'FatturaElettronica' then
    v_anno := public.controlla_anno_fattura_xml(v_doc);
    v_scartate := (v_anno->>'scartati')::int;
    if (v_anno->>'ammessi')::int = 0 then
      return jsonb_build_object('esito', 'fuori_periodo', 'motivo', 'Data documento mancante, non valida o anteriore al 1° gennaio 2026',
                                'sha256', v_sha, 'md5', v_md5, 'fatture', 0, 'scartate_periodo', v_scartate);
    end if;
  elsif v_doc is not null and (xpath('local-name(/*)', v_doc))[1]::text = 'DatiCorrispettivi'
    and not public.controlla_anno_corrispettivo_xml(v_doc) then
    return jsonb_build_object('esito', 'fuori_periodo', 'motivo', 'Data chiusura fuori dal 2026, assente o non valida',
                              'sha256', v_sha, 'md5', v_md5, 'fatture', 0, 'scartate_periodo', 1);
  end if;

  -- Serializza i tentativi sul medesimo originale. Tutti i riferimenti conservano lo stesso ID.
  perform pg_advisory_xact_lock(hashtextextended(v_sha, 0));
  select id, esito_lettura into v_docid, v_esito from public.documenti where sha256=v_sha for update;
  if found and v_esito <> 'errore' then
    if p_drive_id is not null then
      insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
      values (v_docid, p_drive_id, p_percorso, v_md5) on conflict (drive_id) do nothing;
    end if;
    if v_esito = 'letto' and v_scartate = 0 and exists (
      select 1 from public.fatture where documento_id = v_docid and verso = 'ricevuta'
    ) then
      v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
      perform public.aggiorna_lotti_fattura_originale(v_docid, xmlparse(document v_txt));
    end if;
    if v_esito = 'letto' and v_doc is not null then
      update public.fatture f set ddt_xml = public.fattura_ddt_da_xml(x.corpo)
      from xmltable(
        ('/' || public.xp('FatturaElettronica/FatturaElettronicaBody')) passing v_doc
        columns ord for ordinality, corpo xml path '.'
      ) x
      where f.documento_id = v_docid and f.indice_corpo = x.ord
        and f.verso = 'ricevuta' and f.ddt_xml is null;
    end if;
    return jsonb_build_object('esito', 'gia_presente', 'documento_id', v_docid, 'sha256', v_sha, 'scartate_periodo', v_scartate);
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
    if v_doc is null then v_doc := xmlparse(document v_txt); end if;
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
      continue when not public.data_fattura_ammessa_importazione(b.data);
      select sum(public.num(imp)), sum(public.num(iva)) into v_imponibile, v_imposta
      from xmltable(('/*/' || public.xp('DatiBeniServizi/DatiRiepilogo')) passing b.corpo columns
        imp text path (public.xp('ImponibileImporto')), iva text path (public.xp('Imposta')));
      select sum(public.num(r)) into v_ritenuta
      from xmltable(('/*/' || public.xp('DatiGenerali/DatiGeneraliDocumento/DatiRitenuta')) passing b.corpo columns
        r text path (public.xp('ImportoRitenuta')));
      v_totale := public.num(b.totale);

      insert into public.fatture(documento_id, indice_corpo, verso, soggetto_id, tipo_documento, nota_credito,
        numero, data, divisa, imponibile, imposta, totale, ritenuta, netto_da_pagare, bollo, causale,
        denominazione_fornitore_xml, ddt_xml)
      values (v_docid, b.ord, v_verso, v_sogg, btrim(b.tipo), btrim(b.tipo) in ('TD04', 'TD08'),
        btrim(b.numero), left(btrim(b.data), 10)::date, coalesce(nullif(btrim(b.divisa), ''), 'EUR'),
        v_imponibile, v_imposta, v_totale, v_ritenuta,
        case when v_totale is null then null else v_totale - coalesce(v_ritenuta, 0) end,
        public.num(b.bollo), b.causale, case when v_verso = 'ricevuta' then btrim(v_den) end,
        case when v_verso = 'ricevuta' then public.fattura_ddt_da_xml(b.corpo) end)
      returning id into v_fid;

      insert into public.fatture_righe(fattura_id, numero_linea, descrizione, quantita, unita_misura,
        prezzo_unitario, prezzo_totale, aliquota_iva, natura, codici_articolo, lotti_xml, numero_linea_xml)
      select v_fid, r.numero_linea, public.ripara_mojibake(public.descrizione_decodificata(x.des)), public.num(x.q), x.um,
             public.num(x.pu), public.num(x.pt), public.num(x.al), x.nat,
             coalesce((select jsonb_agg(jsonb_build_object('tipo', btrim(c.tipo), 'valore', btrim(c.valore)) order by c.ord)
                       from xmltable(('/*/' || public.xp('CodiceArticolo')) passing r.linea columns
                         ord for ordinality, tipo text path (public.xp('CodiceTipo')),
                         valore text path (public.xp('CodiceValore'))) c
                      where nullif(btrim(c.valore), '') is not null), '[]'::jsonb),
             case when v_verso = 'ricevuta' then public.fattura_lotti_da_xml(r.linea, v_paese, v_piva) else '[]'::jsonb end,
             r.numero_linea_xml
      from public.fattura_righe_numerate(b.corpo) r
      cross join lateral xmltable('/*' passing r.linea columns
        des text path (public.xp('Descrizione')),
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
      get stacked diagnostics v_vincolo = constraint_name;
      if v_vincolo in ('fatture_verso_soggetto_id_tipo_documento_numero_data_key',
                       'fatture_documento_id_indice_corpo_key') then
        v_esito := 'scartato'; v_motivo := 'stessa fattura già presente, letta da un altro file';
      else
        v_esito := 'errore'; v_motivo := sqlstate || ' ' || sqlerrm;
      end if;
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
                            'sha256', v_sha, 'md5', v_md5, 'fatture', v_n, 'scartate_periodo', v_scartate);
end
$function$;

CREATE OR REPLACE FUNCTION public.aggiorna_lotti_fattura_originale(p_documento uuid, p_xml xml)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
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
    SELECT f.id, e.denominazione, e.paese, e.piva, b.corpo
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
    SELECT c.id AS fattura_id, x.numero_linea,
      public.fattura_lotti_da_xml(x.linea, c.paese, c.piva) AS lotti
    FROM corpi c
    CROSS JOIN LATERAL public.fattura_righe_numerate(c.corpo) x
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
$function$;

-- Usa gli stessi fornitori ordinabili mostrati nella pagina Ordini.

CREATE OR REPLACE FUNCTION public.ordine_invia(p_soggetto uuid, p_canale text, p_nota text, p_testo text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_id bigint;
  v_tot numeric;
  v_blocco record;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_canale not in ('whatsapp','email','telefono','altro') then raise exception 'canale non valido'; end if;
  if not exists (
    select 1 from public.ordini_carrello
    where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null
  ) then raise exception 'il carrello di questo fornitore è vuoto'; end if;

  select c.descrizione,
         cp.prodotto,
         cur.unita,
         cur.prezzo,
         low.prezzo_min,
         round(cur.prezzo - low.prezzo_min, 4) as differenza,
         round((cur.prezzo - low.prezzo_min) / low.prezzo_min * 100, 2) as percentuale
    into v_blocco
    from public.ordini_carrello c
    join public.confronto_prezzi_fornitori cp
      on cp.soggetto_id = c.soggetto_id and cp.chiave = c.articolo_chiave
    cross join lateral (
      values
        ('€/pezzo'::text, cp.prezzo_per_pezzo),
        ('€/kg'::text, cp.prezzo_per_kg),
        ('€/litro'::text, cp.prezzo_per_litro)
    ) as cur(unita, prezzo)
    cross join lateral (
      select min(other_price.prezzo) as prezzo_min
      from public.confronto_prezzi_fornitori other_product
      join public.fornitori_scheda fornitore on fornitore.soggetto_id = other_product.soggetto_id
      cross join lateral (
        values
          ('€/pezzo'::text, other_product.prezzo_per_pezzo),
          ('€/kg'::text, other_product.prezzo_per_kg),
          ('€/litro'::text, other_product.prezzo_per_litro)
      ) as other_price(unita, prezzo)
      where other_product.nome_nostro_id = cp.nome_nostro_id
        and other_product.soggetto_id <> cp.soggetto_id
        and other_price.unita = cur.unita
        and not coalesce(fornitore.escluso_magazzino, false)
        and not coalesce(fornitore.cessato, false)
        and other_price.prezzo > 0
    ) low
   where c.soggetto_id = p_soggetto
     and c.ordine_id is null
     and c.rimossa_il is null
     and cp.nome_nostro_id is not null
     and cur.prezzo is not null
     and low.prezzo_min is not null
     and cur.prezzo > low.prezzo_min + 0.00005
   order by case cur.unita when '€/pezzo' then 1 when '€/kg' then 2 else 3 end
   limit 1;

  if found then
    raise exception 'Invio bloccato: % (% ) costa % %; è superiore di % (% %%) rispetto all''offerta più conveniente. Verifica il fornitore prima di inviare.',
      v_blocco.prodotto, v_blocco.descrizione, v_blocco.prezzo, v_blocco.unita,
      v_blocco.differenza, v_blocco.percentuale;
  end if;

  select sum(quantita * prezzo_unitario) into v_tot
  from public.ordini_carrello
  where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null and prezzo_unitario is not null;
  insert into public.ordini (soggetto_id, canale, nota, testo, totale_stimato, creato_da)
  values (p_soggetto, p_canale, nullif(btrim(coalesce(p_nota, '')), ''), p_testo, v_tot, auth.jwt()->>'email')
  returning id into v_id;
  insert into public.ordini_righe (ordine_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota)
  select v_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota
  from public.ordini_carrello
  where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null
  order by id;
  update public.ordini_carrello set ordine_id = v_id
  where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null;
  return v_id;
end
$function$;
