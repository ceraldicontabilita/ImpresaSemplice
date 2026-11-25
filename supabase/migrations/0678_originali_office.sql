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
        numero, data, divisa, imponibile, imposta, totale, ritenuta, netto_da_pagare, bollo, causale)
      values (v_docid, b.ord, v_verso, v_sogg, btrim(b.tipo), btrim(b.tipo) in ('TD04', 'TD08'),
        btrim(b.numero), left(btrim(b.data), 10)::date, coalesce(nullif(btrim(b.divisa), ''), 'EUR'),
        v_imponibile, v_imposta, v_totale, v_ritenuta,
        case when v_totale is null then null else v_totale - coalesce(v_ritenuta, 0) end,
        public.num(b.bollo), b.causale)
      returning id into v_fid;

      insert into public.fatture_righe(fattura_id, numero_linea, descrizione, quantita, unita_misura,
        prezzo_unitario, prezzo_totale, aliquota_iva, natura)
      select v_fid, coalesce(public.num(x.nl)::int, x.ord::int), public.ripara_mojibake(public.descrizione_decodificata(x.des)), public.num(x.q), x.um,
             public.num(x.pu), public.num(x.pt), public.num(x.al), x.nat
      from xmltable(('/*/' || public.xp('DatiBeniServizi/DettaglioLinee')) passing b.corpo columns
        ord for ordinality,
        nl text path (public.xp('NumeroLinea')), des text path (public.xp('Descrizione')),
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
$function$
;

with verificati(sha,formato) as (values
  ('fcb3b5b0db7adc117a099c32acda068fbaeb083d896572da3183b143d0a0d736','docx'),
  ('0737bf2e465e63f30561c72e7e1bafeb75586e007036529b8f6ce3d8e8bbabac','docx'),
  ('da89e956515328a461dabf868e496cc23c18f40103623565e979675d7373afb0','xlsx'),
  ('47aa9a78e988270f73520e8b87b6b329ae90b2be25a59f1ed98b695a0dea3788','docx'),
  ('408ef23cf5051d4790b90089e1b19dbc8d4e46f4ecbbca5bb855c4759e87a01f','docx'),
  ('93c064bc12f0d4b1a02141867a42769296fc950eb945d67ce7d8289c389773a8','docx'),
  ('b9a8dac36791d589e613f7147f609a0738466f7cc0207f145358fdedd293e06f','docx'),
  ('d0453caa8cbdebded9c1b267113e7b76023642a885920fcb7abcb9ef5f682f5f','xlsx'),
  ('403f5fbee9585d17870fcf2bd83afd9e7f6ae5bd6a57ca72ff2f656fd0c16f23','xlsx'),
  ('8af422f6b9087f8eb969a025a7f27e59532fd384cfc80c4961f4256cb2e65fe4','xlsx'),
  ('640e6133cc84eb837f24ced5e7b99e0160edf3ba7448c81b664b0b80b67f6f65','xlsx'),
  ('6966b6cb45267029d85188bf3371ededdb38104d65f7527d26826b8cabddacdd','docx'),
  ('d58c34ce797ecea35fe199e90193125f5091ff89c67df605b37b9e326e5f72ec','docx'),
  ('de2d12ed0c6ccb67d582121e49366b37166fe18f163b8abba68e030f9b31619f','docx'),
  ('6a7b70f75ddbdf163a0cb11760b37ae48f2c16868481be2235fbc41e1a28c2a0','docx'),
  ('39b500856acf279ed94432a26a97145fc6577db9bfd5f5c983222079a0b98c78','docx'),
  ('9d09ba459d50a273a8b1548c26e9cac48c292a6e88814d71c121cbfc33e59cc0','docx'),
  ('7966cefdfefcf206de96ab29f7e73d22fcbde45ce56ed482b51b448ba028fe51','docx'),
  ('5255f6ea8ea411def3b43d6dafbc4f055cb054e6080910adc8ae3a7ee450bd43','xlsx'),
  ('3a451ef427991243e5bc3db7b3880a4390b2767b4e51859b5c7968b5b827309d','xlsx'),
  ('a6bda3aa6c39670330627f9d0f6ccd047a0f64ca6c1baaaed31cad9ba69c94a9','docx'),
  ('722700a04c0610118cfbb732e3316bd00e3ac8690758d1e08c69717a01bbdb79','docx'),
  ('6993cb7632384eef6d7ce41fc1005228e34097ed9aa547e75bcdec7385bc17f7','xlsx'),
  ('7c64f6c0816d080c01881e2112c2380ae17d16eba2db7dc97092924b87784128','xlsx'),
  ('2235ac0cd9a984383e43169ab5530343c09c375cbf4c40395f640ad818104c4e','xlsx'),
  ('a042c439d638823a9f14005751e8fdd74885f9c681343a6486127b7fe26ef60a','docx'),
  ('d2b05c76b144e7400f5308837f895ba98e91a121aca2d9fdc66bc05f89a52eff','docx'),
  ('44626623ebf3eccec161aa3244038b1efd834712be444183f962aab3f65f1b66','docx'),
  ('41410b7926303319e5fe021f6607365bf2cfde7d21ac4206529e01b3e4f04910','docx'),
  ('1aef9bd957d5c29f8c6593e5284507af020387ff2b8335ca6d02a1898db3ab0a','docx'),
  ('e4cca57bb8f37432ef59a63c9698c952d073700e98a523d2dbea544dc0c9867a','docx'),
  ('a81748617dfe34e87ff090c4c2dc311db9e57090c65df422f5a95a4d1151cb0b','docx'),
  ('e70d0cdcda4388f2edad42e4f8bdde1a253a64fb694adc4574eb62a59afcc63e','docx'),
  ('ee99a2cb046569c8f53bb6ee846ad9cf01f02186aa8a534e75f1a48f7217a5d0','xlsx'),
  ('7cdfbe5a845dab2a5a2812fc7db3e11691ebcb5bfc9f508f824ab46b5a11dfdd','docx'),
  ('e3ccd61bfd829087e4f369d20fe445b39a6e3276ad0e388b1f58b01cbfbc52f3','xlsx'),
  ('8734879c57e15efe8048eb9eae83bd086cd2294737cef4b86742f4054e6cbdb6','xlsx'),
  ('dbab5b6a929665074f52032c7a6df88568aa78e2a1917070b20d44eea1f0e8b8','xlsx'),
  ('feea111eab49030cbba3e0f2b0cb68ee81440b10c8e7de5e9476cc66e4568cd2','xlsx'),
  ('ef94c910f0ec6ddb664cf0b31d7374f6f3cbbbdec62322e4fe3b4acd5cc2e6d8','docx'),
  ('ab3defc518c418e38835b2ee1cdd5722c0db1a256c61967f5fd18c2e34341e34','docx'),
  ('77be5c4bf56d069465999fbab772fe12f3cc5fd5ab4b50449d38da355e7ce370','xlsx'),
  ('5dccf06c442978762b8cfcc93e70550dd301e53466069185c33deb402a600b64','xlsx')
), aggiornati as (
  update public.documenti d set esito_lettura='conservato',
    mime=case v.formato when 'xlsx' then 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' else 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' end,
    motivo='Originale Office verificato dal contenuto ('||v.formato||'); conservato per la classificazione.'
  from verificati v where d.sha256=v.sha and d.esito_lettura='errore' and d.motivo like '22021%LATIN1%' returning d.id,d.motivo
)
update public.drive_file f set esito='conservato',motivo=a.motivo from aggiornati a join public.documenti_posizioni p on p.documento_id=a.id
where f.drive_id=p.drive_id and f.esito='errore';

