create function public.ora_chiusura_corrispettivo_2026(p_data text)
returns timestamptz
language plpgsql
stable
set search_path to ''
set timezone to 'Europe/Rome'
as $function$
declare
  valore text := nullif(btrim(p_data), '');
  chiusura timestamptz;
begin
  if valore is null or valore !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}($|[T ])'
     or not pg_input_is_valid(valore, 'timestamp with time zone') then
    return null;
  end if;
  chiusura := valore::timestamptz;
  if (chiusura at time zone 'Europe/Rome')::date between date '2026-01-01' and date '2026-12-31' then
    return chiusura;
  end if;
  return null;
end
$function$;

create function public.controlla_anno_corrispettivo_xml(p_xml xml)
returns boolean
language sql
stable
set search_path to ''
as $function$
  select public.ora_chiusura_corrispettivo_2026(
    (xpath('/*/*[local-name()="DataOraRilevazione"]/text()', p_xml))[1]::text
  ) is not null
$function$;

CREATE OR REPLACE FUNCTION public.analizza_xml_importazione(p_base64 text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  contenuto xml;
  ammesso boolean;
  testo text;
  altri constant jsonb := '{"categoria":"altri"}';
begin
  if current_user not in ('service_role', 'postgres') then
    raise insufficient_privilege using message = 'accesso non consentito';
  end if;

  if p_base64 is null or length(p_base64) > 26666668 then return altri; end if;
  begin
    testo := ltrim(public.testo_da_bytes(decode(p_base64, 'base64')), U&'\FEFF' || E' \r\n\t');
    contenuto := xmlparse(document testo);
  exception when data_exception then
    return altri;
  end;

  if (xpath('local-name(/*)', contenuto))[1]::text = 'FatturaElettronica' then
    return jsonb_build_object('categoria', 'fatture') || public.controlla_anno_fattura_xml(contenuto);
  end if;
  if xpath_exists('/*[local-name()="DatiCorrispettivi"]/*[local-name()="DatiRT"]', contenuto) then
    ammesso := public.controlla_anno_corrispettivo_xml(contenuto);
    return jsonb_build_object('categoria', 'corrispettivi', 'ammessi', ammesso::int, 'scartati', (not ammesso)::int);
  end if;
  return altri;
end
$function$;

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
      return jsonb_build_object('esito', 'fuori_periodo', 'motivo', 'Data documento fuori dal 2026 o assente o non valida',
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
             case when v_verso = 'ricevuta' then public.fattura_lotti_da_xml(x.linea, v_paese, v_piva) else '[]'::jsonb end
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
                            'sha256', v_sha, 'md5', v_md5, 'fatture', v_n, 'scartate_periodo', v_scartate);
end
$function$;

CREATE OR REPLACE FUNCTION public.carica_corrispettivo(p_documento uuid)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_xml xml; t record; v_id uuid; v_ven numeric; v_imp numeric; v_resi numeric; v_ann numeric; v_esito text; v_motivo text;
  v_altri jsonb; v_rilevato timestamptz;
begin
  begin
    select xmlparse(document ltrim(testo, U&'\FEFF' || E' \r\n\t')) into strict v_xml
    from public.documenti_testo where documento_id = p_documento;
    if (xpath('local-name(/*)', v_xml))[1]::text <> 'DatiCorrispettivi' then
      raise exception 'NO:non è un XML di corrispettivi';
    end if;
    select * into strict t from xmltable(('/' || public.xp('DatiCorrispettivi')) passing v_xml columns
      dispositivo text path (public.xp('Trasmissione/Dispositivo/IdDispositivo')),
      progressivo text path (public.xp('Trasmissione/Progressivo')),
      trasmesso text path (public.xp('Trasmissione/DataOraTrasmissione')),
      rilevato text path (public.xp('DataOraRilevazione')),
      ndoc text path (public.xp('DatiRT/Totali/NumeroDocCommerciali')),
      contanti text path (public.xp('DatiRT/Totali/PagatoContanti')),
      elettronico text path (public.xp('DatiRT/Totali/PagatoElettronico')),
      ticket text path (public.xp('DatiRT/Totali/Ticket/PagatoTicket')),
      nticket text path (public.xp('DatiRT/Totali/Ticket/NumeroTicket')),
      sconto text path (public.xp('DatiRT/Totali/ScontoApagare')),
      nr_servizi text path (public.xp('DatiRT/Totali/PagatoNonRiscossoServizi')),
      nr_fatture text path (public.xp('DatiRT/Totali/PagatoNonRiscossoFatture')),
      nr_ssn text path (public.xp('DatiRT/Totali/PagatoNonRiscossoDCRaSSN')),
      nr_omaggio text path (public.xp('DatiRT/Totali/PagatoNonRiscossoOmaggio')),
      nr_altro text path (public.xp('DatiRT/Totali/NonRiscosso')));
    v_rilevato := public.ora_chiusura_corrispettivo_2026(t.rilevato);
    if v_rilevato is null then return 'fuori_periodo'; end if;
    if nullif(btrim(t.dispositivo), '') is null or nullif(btrim(t.progressivo), '') is null then
      raise exception 'NO:dispositivo o numero di chiusura non letti';
    end if;

    select sum(public.num(iva)), sum(coalesce(public.num(parz), public.num(amm)) + coalesce(public.num(iva), 0)),
           sum(public.num(resi)), sum(public.num(ann))
      into v_imp, v_ven, v_resi, v_ann
    from xmltable(('/*/' || public.xp('DatiRT/Riepilogo')) passing v_xml columns
      iva text path (public.xp('IVA/Imposta')), amm text path (public.xp('Ammontare')), parz text path (public.xp('ImportoParziale')),
      resi text path (public.xp('TotaleAmmontareResi')), ann text path (public.xp('TotaleAmmontareAnnulli')));

    v_altri := null;

    insert into public.corrispettivi(documento_id, dispositivo, progressivo, rilevato_il, data, trasmesso_il, documenti_commerciali,
      venduto, imposta, pagato_contanti, pagato_elettronico, pagato_ticket, numero_ticket, non_riscosso, sconto_a_pagare, resi, annulli, altri_totali)
    values (p_documento, btrim(t.dispositivo), btrim(t.progressivo)::int, v_rilevato,
      (v_rilevato at time zone 'Europe/Rome')::date, nullif(btrim(t.trasmesso), '')::timestamptz, public.num(t.ndoc)::int,
      v_ven, v_imp, public.num(t.contanti), public.num(t.elettronico), public.num(t.ticket), public.num(t.nticket)::int,
      case when coalesce(t.nr_servizi, t.nr_fatture, t.nr_ssn, t.nr_omaggio, t.nr_altro) is null then null
           else coalesce(public.num(t.nr_servizi), 0) + coalesce(public.num(t.nr_fatture), 0) + coalesce(public.num(t.nr_ssn), 0)
              + coalesce(public.num(t.nr_omaggio), 0) + coalesce(public.num(t.nr_altro), 0) end,
      public.num(t.sconto), v_resi, v_ann, v_altri)
    returning id into v_id;

    insert into public.corrispettivi_iva(corrispettivo_id, aliquota_iva, natura, imposta, ammontare, importo_parziale, resi, annulli)
    select v_id, public.num(x.al), nullif(btrim(x.nat), ''), public.num(x.iva), public.num(x.amm), public.num(x.parz), public.num(x.resi), public.num(x.ann)
    from xmltable(('/*/' || public.xp('DatiRT/Riepilogo')) passing v_xml columns
      al text path (public.xp('IVA/AliquotaIVA')), iva text path (public.xp('IVA/Imposta')), nat text path (public.xp('Natura')),
      amm text path (public.xp('Ammontare')), parz text path (public.xp('ImportoParziale')),
      resi text path (public.xp('TotaleAmmontareResi')), ann text path (public.xp('TotaleAmmontareAnnulli'))) x;
    v_esito := 'letto'; v_motivo := null;
  exception
    when unique_violation then v_esito := 'scartato'; v_motivo := 'stessa chiusura (dispositivo e numero) già presente da un altro file';
    when others then v_esito := 'conservato';
      v_motivo := case when sqlerrm like 'NO:%' then substr(sqlerrm, 4) else 'corrispettivo non letto: ' || sqlstate || ' ' || sqlerrm end;
  end;
  update public.documenti set tipo = 'corrispettivo_xml', esito_lettura = v_esito, motivo = v_motivo where id = p_documento;
  return v_esito;
end
$function$;
