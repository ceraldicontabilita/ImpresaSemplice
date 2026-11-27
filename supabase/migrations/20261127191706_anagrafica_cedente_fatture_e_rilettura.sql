SET LOCAL search_path TO public, pg_catalog;

ALTER TABLE public.fornitori_contatti_letti
  ADD COLUMN dati_cedente jsonb,
  ADD COLUMN esito_rilettura text,
  ADD COLUMN riletto_il timestamptz;

COMMENT ON COLUMN public.fornitori_contatti_letti.dati_cedente IS
  'Anagrafica del CedentePrestatore letta dall''originale della fattura ricevuta con la stessa impronta.';

CREATE FUNCTION public.fornitore_registra_cedente(p_sha256 text, p_cedente jsonb)
RETURNS uuid
LANGUAGE plpgsql
SET search_path TO ''
AS $f$
DECLARE
  v_soggetto uuid;
  v_documento uuid;
  v_dati jsonb;
BEGIN
  IF coalesce(auth.role(), '') NOT IN ('service_role','') THEN
    RAISE EXCEPTION 'non autorizzato';
  END IF;

  SELECT f.soggetto_id, f.documento_id
    INTO v_soggetto, v_documento
    FROM public.fatture f JOIN public.documenti d ON d.id=f.documento_id
    JOIN public.soggetti s ON s.id=f.soggetto_id
   WHERE d.sha256=p_sha256 AND f.verso='ricevuta'
     AND (s.partita_iva=nullif(btrim(p_cedente->>'partita_iva'),'')
           AND s.paese=upper(coalesce(nullif(btrim(p_cedente->>'paese'),''),'IT'))
       OR nullif(btrim(p_cedente->>'partita_iva'),'') IS NULL AND s.partita_iva IS NULL
           AND upper(s.codice_fiscale)=upper(nullif(btrim(p_cedente->>'codice_fiscale'),'')))
   ORDER BY f.indice_corpo LIMIT 1;
  IF v_documento IS NULL THEN RETURN NULL; END IF;

  SELECT jsonb_object_agg(key, value) INTO v_dati
  FROM jsonb_each(p_cedente)
  WHERE key IN ('denominazione','partita_iva','paese','codice_fiscale','indirizzo','numero_civico',
    'cap','comune','provincia','nazione','telefono','email_contatti','contenitore')
    AND jsonb_typeof(value)='string' AND char_length(value#>>'{}')<=256;
  IF v_dati IS NULL THEN RETURN NULL; END IF;

  INSERT INTO public.fornitori_contatti_letti(documento_id,soggetto_id,esito,dati_cedente,esito_rilettura,riletto_il)
  VALUES(v_documento,v_soggetto,'letto',v_dati,'letto',now())
  ON CONFLICT(documento_id) DO UPDATE SET
    dati_cedente=coalesce(public.fornitori_contatti_letti.dati_cedente,'{}'::jsonb)||excluded.dati_cedente,
    esito_rilettura='letto',riletto_il=now()
  WHERE public.fornitori_contatti_letti.soggetto_id=excluded.soggetto_id;
  RETURN CASE WHEN FOUND THEN v_soggetto END;
END
$f$;

CREATE OR REPLACE FUNCTION public.fornitore_contatti_da_xml(p_base64 text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_bytes bytea := decode(p_base64, 'base64');
  v_sha text := encode(sha256(v_bytes), 'hex');
  v_txt text; v_doc xml; h record; v_soc text; v_sogg uuid; v_docid uuid;
  v_tel text; v_mail text; v_pec text; v_iban text; v_esito text := 'letto';
  a public.fornitori_anagrafica; v_na text[]; v_presi text[] := '{}';
begin
  select id into v_docid from public.documenti where sha256 = v_sha;
  v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
  if left(v_txt, 1) <> '<' then return jsonb_build_object('esito', 'non_xml'); end if;
  begin
    v_doc := xmlparse(document v_txt);
  exception when others then
    return jsonb_build_object('esito', 'xml_non_leggibile');
  end;
  if (xpath('local-name(/*)', v_doc))[1]::text <> 'FatturaElettronica' then
    return jsonb_build_object('esito', 'non_fattura');
  end if;

  select * into h from xmltable(
    ('/' || public.xp('FatturaElettronica/FatturaElettronicaHeader')) passing v_doc columns
    ced_piva text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdCodice')),
    ced_cf   text path (public.xp('CedentePrestatore/DatiAnagrafici/CodiceFiscale')),
    ced_paese text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdPaese')),
    ced_den text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Denominazione')),
    ced_nome text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Nome')),
    ced_cognome text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Cognome')),
    ced_sede text path (public.xp('CedentePrestatore/Sede/Indirizzo')),
    ced_civico text path (public.xp('CedentePrestatore/Sede/NumeroCivico')),
    ced_cap text path (public.xp('CedentePrestatore/Sede/CAP')),
    ced_comune text path (public.xp('CedentePrestatore/Sede/Comune')),
    ced_prov text path (public.xp('CedentePrestatore/Sede/Provincia')),
    ced_nazione text path (public.xp('CedentePrestatore/Sede/Nazione')),
    tel      text path (public.xp('CedentePrestatore/Contatti/Telefono')),
    mail     text path (public.xp('CedentePrestatore/Contatti/Email'))) limit 1;
  if not found then return jsonb_build_object('esito', 'senza_intestazione'); end if;

  select valore into v_soc from public.impostazioni where chiave = 'partita_iva_societa';
  if h.ced_piva is not null and h.ced_piva = v_soc then return jsonb_build_object('esito', 'fattura_emessa'); end if;

  v_sogg := public.fornitore_registra_cedente(v_sha, jsonb_strip_nulls(jsonb_build_object(
    'partita_iva', nullif(btrim(h.ced_piva), ''), 'codice_fiscale', nullif(btrim(h.ced_cf), ''),
    'paese', nullif(btrim(h.ced_paese), ''),
    'denominazione', coalesce(nullif(btrim(h.ced_den), ''), nullif(btrim(concat_ws(' ',h.ced_nome,h.ced_cognome)),'')),
    'indirizzo', nullif(btrim(h.ced_sede), ''), 'numero_civico', nullif(btrim(h.ced_civico), ''),
    'cap', nullif(btrim(h.ced_cap), ''), 'comune', nullif(btrim(h.ced_comune), ''),
    'provincia', nullif(btrim(h.ced_prov), ''), 'nazione', nullif(btrim(h.ced_nazione), ''),
    'telefono', nullif(btrim(h.tel), ''), 'email_contatti', nullif(btrim(h.mail), '')
  )));
  if v_sogg is null then return jsonb_build_object('esito', 'originale_o_fornitore_non_corrispondente'); end if;

  v_tel := nullif(btrim(regexp_replace(coalesce(h.tel, ''), '\s+', ' ', 'g')), '');
  if v_tel is not null and v_tel !~ '[0-9]{5,}' then v_tel := null; end if;
  v_mail := nullif(lower(btrim(coalesce(h.mail, ''))), '');
  if v_mail is not null and (v_mail !~ '^[^@\s,;<>]+@[^@\s,;<>]+\.[a-z]{2,}$' or v_mail ~ '^(no[._-]?reply|mailer-daemon)@' or v_mail ~ '@(pec\.)?fatturapa\.it$') then v_mail := null; end if;
  if v_mail ~ '(@pec\.|\.pec\.|pec\.it$|legalmail|postecert|arubapec|pecimprese|@cert\.|\.cert\.|sicurezzapostale|registerpec|mypec|pec-legal|gigapec|cgn\.legal)' then
    v_pec := v_mail; v_mail := null;
  end if;
  v_iban := nullif(upper(regexp_replace(coalesce(
    (xpath('//' || public.xp('DatiPagamento/DettaglioPagamento/IBAN') || '/text()', v_doc))[1]::text, ''), '\s+', '', 'g')), '');
  if v_iban is not null and v_iban !~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$' then v_iban := null; end if;

  select * into a from public.fornitori_anagrafica where soggetto_id = v_sogg;
  if not found then
    v_esito := 'fornitore_senza_scheda';
  else
    v_na := coalesce(a.non_applicabile, '{}');
    if v_tel  is not null and nullif(btrim(coalesce(a.telefono, '')), '') is null and not ('telefono' = any(v_na)) then v_presi := array_append(v_presi, 'telefono'); else v_tel := null; end if;
    if v_mail is not null and nullif(btrim(coalesce(a.email, '')), '') is null and not ('email' = any(v_na)) then v_presi := array_append(v_presi, 'email'); else v_mail := null; end if;
    if v_pec  is not null and nullif(btrim(coalesce(a.pec, '')), '') is null and not ('pec' = any(v_na)) then v_presi := array_append(v_presi, 'pec'); else v_pec := null; end if;
    if v_iban is not null and nullif(btrim(coalesce(a.iban, '')), '') is null then v_presi := array_append(v_presi, 'iban'); else v_iban := null; end if;
    if cardinality(v_presi) > 0 then
      update public.fornitori_anagrafica
         set telefono = coalesce(v_tel, telefono), email = coalesce(v_mail, email),
             pec = coalesce(v_pec, pec), iban = coalesce(v_iban, iban),
             aggiornato_il = now(), aggiornato_da = 'fattura XML'
       where chiave = a.chiave;
      v_esito := 'riempito';
    else
      v_esito := 'niente_di_nuovo';
    end if;
  end if;

  if v_docid is not null then
    insert into public.fornitori_contatti_letti (documento_id, soggetto_id, telefono, email, pec, iban, esito)
    values (v_docid, v_sogg, v_tel, v_mail, v_pec, v_iban, v_esito)
    on conflict (documento_id) do update set esito = excluded.esito, letto_il = now(),
      telefono = coalesce(excluded.telefono, public.fornitori_contatti_letti.telefono),
      email = coalesce(excluded.email, public.fornitori_contatti_letti.email),
      pec = coalesce(excluded.pec, public.fornitori_contatti_letti.pec),
      iban = coalesce(excluded.iban, public.fornitori_contatti_letti.iban);
  end if;
  return jsonb_build_object('esito', v_esito, 'soggetto_id', v_sogg, 'presi', v_presi);
end
$function$;

CREATE OR REPLACE VIEW public.fornitori_contatti_da_leggere WITH (security_invoker=true) AS
SELECT f.soggetto_id, f.documento_id, pos.ids[1] AS drive_id, f.data, pos.ids AS drive_ids, d.sha256
FROM (
  SELECT f.soggetto_id,f.documento_id,max(f.data) data FROM public.fatture f
  WHERE f.verso='ricevuta' GROUP BY f.soggetto_id,f.documento_id
) f
JOIN public.documenti d ON d.id=f.documento_id
LEFT JOIN public.fornitori_contatti_letti l ON l.documento_id=f.documento_id
CROSS JOIN LATERAL (
  SELECT array_agg(p.drive_id ORDER BY (i.sparito_il IS NULL) DESC,p.visto_il DESC NULLS LAST,p.id DESC) ids
  FROM public.documenti_posizioni p
  LEFT JOIN public.drive_inventario i ON i.drive_id=p.drive_id
  WHERE p.documento_id=f.documento_id AND p.drive_id IS NOT NULL
) pos
WHERE l.riletto_il IS NULL AND pos.ids[1] IS NOT NULL;

CREATE FUNCTION public.fornitori_compila_da_fatture()
RETURNS jsonb
LANGUAGE plpgsql
SET search_path TO ''
AS $f$
DECLARE
  v_anagrafiche integer;
BEGIN
  IF coalesce(auth.role(),'') NOT IN ('service_role','') THEN RAISE EXCEPTION 'non autorizzato'; END IF;
  WITH cedenti AS MATERIALIZED (
    SELECT l.soggetto_id,l.documento_id,f.data,l.dati_cedente,
      nullif(lower(btrim(l.dati_cedente->>'email_contatti')),'') email_letta,
      nullif(btrim(l.dati_cedente->>'telefono'),'') telefono_letto
    FROM public.fornitori_contatti_letti l
    JOIN LATERAL (SELECT max(a.data) data FROM public.fatture a WHERE a.documento_id=l.documento_id AND a.verso='ricevuta') f ON f.data IS NOT NULL
    WHERE l.dati_cedente IS NOT NULL
  ), recapiti AS (
    SELECT soggetto_id,data,documento_id,dati_cedente,
      CASE WHEN email_letta ~ '^[^@\s,;<>]+@[^@\s,;<>]+\.[a-z]{2,}$'
        AND email_letta !~ '^(no[._-]?reply|mailer-daemon)@'
        AND email_letta !~ '@(pec\.)?fatturapa\.it$'
        THEN email_letta END recapito,
      CASE WHEN length(regexp_replace(telefono_letto,'[^0-9]','','g'))>=5 THEN telefono_letto END telefono
    FROM cedenti
  ), tipi AS (
    SELECT *, recapito ~ '(@pec\.|\.pec\.|pec\.it$|legalmail|postecert|arubapec|pecimprese|@cert\.|\.cert\.|sicurezzapostale|registerpec|mypec|pec-legal|gigapec|cgn\.legal)' e_pec
    FROM recapiti
  ), proposte AS (
    SELECT soggetto_id,
      (array_agg(recapito ORDER BY data DESC,documento_id) FILTER(WHERE NOT e_pec))[1] email,
      (array_agg(recapito ORDER BY data DESC,documento_id) FILTER(WHERE e_pec))[1] pec,
      (array_agg(telefono ORDER BY data DESC,documento_id) FILTER(WHERE telefono IS NOT NULL))[1] telefono,
      (array_agg(dati_cedente->>'codice_fiscale' ORDER BY data DESC,documento_id) FILTER(WHERE dati_cedente ? 'codice_fiscale'))[1] codice_fiscale
    FROM tipi GROUP BY 1
  ), mancanti AS (
    SELECT a.chiave,
      CASE WHEN nullif(btrim(a.email),'') IS NULL AND NOT ('email'=ANY(coalesce(a.non_applicabile,'{}'))) THEN p.email END email,
      CASE WHEN nullif(btrim(a.pec),'') IS NULL AND NOT ('pec'=ANY(coalesce(a.non_applicabile,'{}'))) THEN p.pec END pec,
      CASE WHEN nullif(btrim(a.telefono),'') IS NULL AND NOT ('telefono'=ANY(coalesce(a.non_applicabile,'{}'))) THEN p.telefono END telefono,
      CASE WHEN nullif(btrim(a.codice_fiscale),'') IS NULL THEN p.codice_fiscale END codice_fiscale
    FROM proposte p JOIN public.fornitori_anagrafica a ON a.soggetto_id=p.soggetto_id
    WHERE NOT coalesce(a.cessato,false)
  )
  UPDATE public.fornitori_anagrafica a SET
    email=coalesce(nullif(btrim(a.email),''),m.email),pec=coalesce(nullif(btrim(a.pec),''),m.pec),
    telefono=coalesce(nullif(btrim(a.telefono),''),m.telefono),
    codice_fiscale=coalesce(nullif(btrim(a.codice_fiscale),''),m.codice_fiscale),
    aggiornato_il=now(),aggiornato_da='rilettura fatture ricevute'
  FROM mancanti m WHERE a.chiave=m.chiave
    AND (m.email IS NOT NULL OR m.pec IS NOT NULL OR m.telefono IS NOT NULL OR m.codice_fiscale IS NOT NULL)
    AND (m.email IS NOT NULL AND nullif(btrim(a.email),'') IS NULL 
      OR m.pec IS NOT NULL AND nullif(btrim(a.pec),'') IS NULL
      OR m.telefono IS NOT NULL AND nullif(btrim(a.telefono),'') IS NULL
      OR m.codice_fiscale IS NOT NULL AND nullif(btrim(a.codice_fiscale),'') IS NULL);
  GET DIAGNOSTICS v_anagrafiche=ROW_COUNT;
  RETURN jsonb_build_object('anagrafiche_completate',v_anagrafiche);
END
$f$;
