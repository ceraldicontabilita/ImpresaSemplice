-- 0657: pagina «Cose da guardare» (titolare 23/11/2026, stile chiaro con la coda «Serve a te»).
-- Una funzione sola dice cosa c'è da guardare adesso, leggendo solo viste e tabelle già esistenti (nessun dato nuovo):
-- cifre in alto, elenco «Serve a te» (rosso = da fare, giallo = da controllare, info = da sapere) e l'esito dei tributi (la cifra torna?).
-- La versione pubblica controlla ammesso(); quella interna (schema privato) serve ai controlli dal database.
create or replace function privato.cose_da_guardare_interna() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
declare
  v_cifre jsonb; v_voci jsonb := '[]'::jsonb; v_trib jsonb;
  n integer; x numeric; t text;
begin
  select jsonb_build_array(
    jsonb_build_object('etichetta', 'F24 letti (senza doppi)', 'valore', (select count(*) from public.f24_unici)::text, 'nota', to_char((select coalesce(sum(saldo), 0) from public.f24_unici), 'FM999G999G990') || ' € di saldo'),
    jsonb_build_object('etichetta', 'F24 collegati alla banca', 'valore', (select count(*) from public.f24_movimenti where attivo)::text, 'nota', ''),
    jsonb_build_object('etichetta', 'Tributi: la cifra torna', 'valore', (select count(*) from public.tributi_fascicolo where controllo_importo = 'torna')::text, 'nota', ''),
    jsonb_build_object('etichetta', 'Promemoria aperti', 'valore', (select count(*) from public.promemoria_titolare where stato = 'aperto')::text, 'nota', '')) into v_cifre;

  -- pagamenti in banca all'Agenzia senza F24
  select count(*), max(importo) into n, x from public.f24_banca_movimenti_senza_f24;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'banca_senza_f24', 'gravita', 'rosso', 'quanti', n, 'titolo', n || ' pagamenti in banca senza F24',
      'dettaglio', 'il più alto è di ' || to_char(x, 'FM999G999G990D00') || ' €: l''F24 manca in archivio o va collegato', 'pagina', 's6/f24'); end if;
  -- F24 del periodo della banca senza movimento
  select count(*) into n from public.f24_unici f where f.saldo > 0 and f.data_versamento >= date '2017-10-02' and not exists (select 1 from public.f24_movimenti m where m.f24_id = f.id and m.attivo);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'f24_senza_banca', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' F24 senza movimento di banca',
      'dettaglio', 'aprili e usa «Cerca il movimento di banca»: molti sono F24 allo sportello 2017-2019', 'pagina', 's6/f24'); end if;
  -- tributi con la cifra che non torna
  select count(*), coalesce(sum(abs(differenza)), 0) into n, x from public.tributi_fascicolo where controllo_importo in ('pagato in più', 'pagato meno del dovuto');
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'tributi_importo', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' tributi con la cifra che non torna',
      'dettaglio', 'differenza totale ' || to_char(x, 'FM999G999G990D00') || ' €: pagato in più o in meno senza un ravvedimento che lo spieghi', 'pagina', 's5/tributi'); end if;
  -- rate di rateizzo scadute senza pagamento collegato
  select coalesce(sum(rate_scadute_da_associare), 0) into n from public.riscossione_rateizzi_elenco;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'rate_scadute', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' rate di rateizzo scadute senza pagamento collegato',
      'dettaglio', 'collega il bonifico, l''F24 o il bollettino dal dettaglio del piano', 'pagina', 's5/avvisi'); end if;
  -- bonifici a persone non ancora nel partitario
  select count(*) into n from privato.bonifici_dipendenti_da_associare_interna;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'bonifici_da_associare', 'gravita', 'giallo', 'quanti', n, 'titolo', n || ' bonifici a persone da associare',
      'dettaglio', 'scegli la persona: il bonifico entra come pagamento sulla sua posizione', 'pagina', 's12/fascicolo-paghe'); end if;
  -- comunicazioni UNILAV e dimissioni non ancora viste
  select count(*) into n from public.unilav_letti where visto_il is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'unilav_da_vedere', 'gravita', 'info', 'quanti', n, 'titolo', n || ' comunicazioni di lavoro da vedere',
      'dettaglio', 'assunzioni, proroghe, cessazioni e dimissioni lette dalla posta', 'pagina', 's11/anagrafica'); end if;
  -- cedolini il cui PDF è la stampa di controllo
  select count(*) into n from public.cedolini c join public.documenti_testo d on d.documento_id = c.documento_id
    where c.anno >= 2023 and (d.testo like '%STAMPA DI CONTROLLO%' or d.testo like '%Elaborazione di controllo%');
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'cedolini_controllo', 'gravita', 'info', 'quanti', n, 'titolo', n || ' cedolini con la stampa di controllo come PDF',
      'dettaglio', 'se arriva la versione definitiva sostituisce la stampa di controllo', 'pagina', 's12/cedolini'); end if;
  -- 13ª e 14ª lette dall'elenco dello studio, senza PDF
  select count(*) into n from public.partitario_stipendi where nota like '[0653]%' or nota like '[0654]%';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'tredicesime_senza_pdf', 'gravita', 'info', 'quanti', n, 'titolo', n || ' cedolini di 13ª e 14ª senza PDF',
      'dettaglio', 'il netto è letto dall''elenco dello studio; il cedolino separato non è in archivio', 'pagina', 's12/fascicolo-paghe'); end if;

  select coalesce(jsonb_agg(jsonb_build_object('etichetta', e, 'quanti', q) order by o), '[]'::jsonb) into v_trib
  from (select controllo_importo e, count(*) q, case controllo_importo when 'torna' then 1 when 'pagato in più (ravvedimento)' then 2 when 'pagato in più: dovuto provvisorio' then 3
                                                  when 'pagato in più' then 4 when 'pagato meno del dovuto' then 5 else 6 end o
        from public.tributi_fascicolo where controllo_importo is not null and controllo_importo <> 'pagato senza dovuto' group by 1) z;

  return jsonb_build_object('cifre', v_cifre, 'voci', v_voci, 'tributi', v_trib);
end $fn$;
revoke all on function privato.cose_da_guardare_interna() from public, anon, authenticated;

create or replace function public.cose_da_guardare() returns jsonb
language plpgsql stable security definer set search_path = public as $fn$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  return privato.cose_da_guardare_interna();
end $fn$;
revoke all on function public.cose_da_guardare() from public, anon;
grant execute on function public.cose_da_guardare() to authenticated;
