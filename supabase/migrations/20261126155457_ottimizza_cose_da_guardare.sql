-- La pagina iniziale scadeva perché la vista tributi_fascicolo, costosa, veniva letta tre volte.
-- Aggrega conteggi, differenze e ripartizione per stato in una sola scansione.
create or replace function privato.cose_da_guardare_interna() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare
  v_cifre jsonb; v_voci jsonb := '[]'::jsonb; v_trib jsonb;
  n integer; x numeric; t text;
  n_tributi_torna integer := 0;
  n_tributi_differenza integer := 0;
  importo_tributi_differenza numeric := 0;
begin
  with gruppi as (
    select controllo_importo e, count(*) q, coalesce(sum(abs(differenza)), 0) differenza,
      case controllo_importo
        when 'torna' then 1
        when 'pagato in più (ravvedimento)' then 2
        when 'pagato in più: dovuto provvisorio' then 3
        when 'pagato in più' then 4
        when 'pagato meno del dovuto' then 5
        else 6
      end o
    from public.tributi_fascicolo
    where controllo_importo is not null
      and controllo_importo <> 'pagato senza dovuto'
    group by controllo_importo
  )
  select
    coalesce(sum(q) filter (where e = 'torna'), 0)::integer,
    coalesce(sum(q) filter (where e in ('pagato in più', 'pagato meno del dovuto')), 0)::integer,
    coalesce(sum(differenza) filter (where e in ('pagato in più', 'pagato meno del dovuto')), 0),
    coalesce(jsonb_agg(jsonb_build_object('etichetta', e, 'quanti', q) order by o), '[]'::jsonb)
  into n_tributi_torna, n_tributi_differenza, importo_tributi_differenza, v_trib
  from gruppi;

  select jsonb_build_array(
    jsonb_build_object('etichetta', 'F24 letti (senza doppi)', 'valore', (select count(*) from public.f24_unici)::text, 'nota', to_char((select coalesce(sum(saldo), 0) from public.f24_unici), 'FM999G999G990') || ' € di saldo'),
    jsonb_build_object('etichetta', 'F24 collegati alla banca', 'valore', (select count(*) from public.f24_movimenti where attivo)::text, 'nota', ''),
    jsonb_build_object('etichetta', 'Tributi: la cifra torna', 'valore', n_tributi_torna::text, 'nota', ''),
    jsonb_build_object('etichetta', 'Promemoria aperti', 'valore', (select count(*) from public.promemoria_titolare where stato = 'aperto')::text, 'nota', '')) into v_cifre;

  select count(*), max(importo) into n, x from public.f24_banca_movimenti_senza_f24;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'banca_senza_f24', 'gravita', 'rosso', 'quanti', n, 'titolo', n || ' pagamenti in banca senza F24',
      'dettaglio', 'il più alto è di ' || to_char(x, 'FM999G999G990D00') || ' €: l''F24 manca in archivio o va collegato', 'pagina', 's6/f24'); end if;
  select count(*) into n from public.f24_unici f where f.saldo > 0 and f.data_versamento >= date '2017-10-02' and not exists (select 1 from public.f24_movimenti m where m.f24_id = f.id and m.attivo);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'f24_senza_banca', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' F24 senza movimento di banca',
      'dettaglio', 'aprili e usa «Cerca il movimento di banca»: molti sono F24 allo sportello 2017-2019', 'pagina', 's6/f24'); end if;
  if n_tributi_differenza > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'tributi_importo', 'gravita', 'giallo', 'quanti', n_tributi_differenza, 'titolo', n_tributi_differenza || ' tributi con la cifra che non torna',
      'dettaglio', 'differenza totale ' || to_char(importo_tributi_differenza, 'FM999G999G990D00') || ' €: pagato in più o in meno senza un ravvedimento che lo spieghi', 'pagina', 's5/tributi'); end if;
  select coalesce(sum(rate_scadute_da_associare), 0) into n from public.riscossione_rateizzi_elenco;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'rate_scadute', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' rate di rateizzo scadute senza pagamento collegato',
      'dettaglio', 'collega il bonifico, l''F24 o il bollettino dal dettaglio del piano', 'pagina', 's5/avvisi'); end if;
  select count(*) into n from privato.bonifici_dipendenti_da_associare_interna;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'bonifici_da_associare', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' bonifici a persone da associare',
      'dettaglio', 'scegli la persona: il bonifico entra come pagamento sulla sua posizione', 'pagina', 's12/fascicolo-paghe'); end if;
  select count(*) into n from public.unilav_letti where visto_il is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'unilav_da_vedere', 'gravita', 'info', 'quanti', n, 'titolo', n || ' comunicazioni di lavoro da vedere',
      'dettaglio', 'assunzioni, proroghe, cessazioni e dimissioni lette dalla posta', 'pagina', 's11/anagrafica'); end if;
  select count(*) into n from public.cedolini c join public.documenti_testo d on d.documento_id = c.documento_id
    where c.anno >= 2023 and (d.testo like '%STAMPA DI CONTROLLO%' or d.testo like '%Elaborazione di controllo%');
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'cedolini_controllo', 'gravita', 'info', 'quanti', n, 'titolo', n || ' cedolini con la stampa di controllo come PDF',
      'dettaglio', 'se arriva la versione definitiva sostituisce la stampa di controllo', 'pagina', 's12/cedolini'); end if;
  select count(*) into n from public.partitario_stipendi where nota like '[0653]%' or nota like '[0654]%';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'tredicesime_senza_pdf', 'gravita', 'info', 'quanti', n, 'titolo', n || ' cedolini di 13ª e 14ª senza PDF',
      'dettaglio', 'il netto è letto dall''elenco dello studio; il cedolino separato non è in archivio', 'pagina', 's12/fascicolo-paghe'); end if;

  return jsonb_build_object('cifre', v_cifre, 'voci', v_voci, 'tributi', v_trib);
end $fn$;

revoke all on function privato.cose_da_guardare_interna() from public, anon, authenticated;
