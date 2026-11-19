-- Revisione dei 627 documenti senza conferma dal contenuto e nomi dei fogli presenze (19/11/2026).
-- Sul database: giudizi applicati il 19/11/2026 (in categorie_correzioni, con il motivo), 0413_censimento_nomi_presenze, 0413b.
--
-- Giudizi (dati già applicati, non ripetibili da questo file perché lo stato «da rinominare non approvato» non esiste più):
--   333 fogli presenze dello studio paghe: confermati (letti giorno per giorno da presenze_consulente);
--   251 «Personale - prospetti paghe»: sono fogli presenze del Libro unico -> «Personale - presenze»,
--       tipo «presenze: foglio del Libro unico (stampa definitiva)»;
--    18 fatture estere: confermate (lette da fatture_estere);
--    17 documenti singoli confermati leggendo il testo (noleggio, estratti conto e solleciti di fornitori, POS, recupero crediti telefonia);
--     4 letti dal testo che dà Drive perché quello in archivio era illeggibile: estratto conto del noleggiatore -> «Auto e noleggio»;
--       atto notarile di donazione tra familiari (1992) -> «File personali - altri intestatari»;
--       proposta Numia di modifica delle condizioni POS (confermata); pagamento CBILL al Comune di Napoli (confermato);
--     3 F24 dal Cassetto fiscale con il testo cifrato (ogni carattere vale 288 meno il suo codice; nel testo in archivio
--       mancano gli zeri): non decifrati, segnati nel tipo.

-- Fogli presenze: nome con mese, persona e tipo di stampa, letti nel foglio
-- (periodo di riferimento e codice fiscale stanno nell'intestazione; la persona si trova dal codice fiscale nell'anagrafica).
create or replace view public.censimento_nomi_presenze_proposta with (security_invoker = true) as
with f as (
  select c.documento_id, c.nome_nuovo, regexp_replace(left(t.testo, 1500), '\s+', ' ', 'g') x,
         t.testo ~ 'STAMPA DI CONTROLLO' controllo
  from public.censimento_contenuto c
  join public.documenti d on d.id = c.documento_id
  join public.documenti_testo t on t.documento_id = c.documento_id
  where d.categoria = 'Personale - presenze' and c.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$'
), m as (
  select f.*, regexp_match(x, 'P\.A\.T\. INAIL ([A-Za-z]+) (\d{4}) [A-Za-z ]{0,40}?([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])') r from f
)
select m.documento_id, m.nome_nuovo nome_prima,
       public.nome_pulito('Presenze ' || r[2] || '-' ||
         lpad((array_position(array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'], lower(r[1])))::text, 2, '0')
         || ' - ' || coalesce((select max(dip.nominativo) from public.dipendenti dip where dip.codice_fiscale = r[3]), 'CF ' || r[3])
         || case when m.controllo then ' (stampa di controllo)' else ' (foglio del Libro unico)' end)
       || substring(m.nome_nuovo from ' \[[0-9a-f]{6}\][^\]]*$') nome_presenze
from m
where r is not null
  and array_position(array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'], lower(r[1])) is not null;

create or replace function public.censimento_nomi_presenze() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set nome_nuovo = p.nome_presenze
  from public.censimento_nomi_presenze_proposta p
  where p.documento_id = c.documento_id and p.nome_presenze is distinct from c.nome_nuovo;
  get diagnostics n = row_count; return n;
end $function$;

create or replace function public.censimento_giro(p_limite integer default 1500) returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_riletti integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set categoria_vista = '(da ricensire)'
  where c.categoria_vista is distinct from '(da ricensire)'
    and (exists (select 1 from public.f24 f where f.documento_id = c.documento_id and f.creato_il > c.censito_il)
      or exists (select 1 from public.f24_modelli m where m.documento_id = c.documento_id and m.creato_il > c.censito_il));
  get diagnostics v_riletti = row_count;
  return jsonb_build_object(
    'f24_letti_dopo', v_riletti,
    'censiti', public.censisci_contenuto(p_limite),
    'cartelle_f24', public.censimento_cartelle_f24(),
    'cartelle_riscossione', public.censimento_cartelle_riscossione(),
    'cartelle_ricevute_personali', public.censimento_cartelle_ricevute_personali(),
    'cartelle_atti_legali', public.censimento_cartelle_atti_legali(),
    'nomi_ricchi', public.censimento_nomi_ricchi(),
    'nomi_cu', public.censimento_nomi_cu(),
    'nomi_f24_modelli', public.censimento_nomi_f24_modelli(),
    'nomi_presenze', public.censimento_nomi_presenze());
end $function$;

-- L'approvazione automatica degli spostamenti non tira più fuori file da «99 Copie da eliminare»:
-- quelli si decidono uno a uno (potrebbero essere davvero doppioni).
create or replace function public.censimento_approva_spostamenti() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set approvato_il = now()
  from public.censimento_confronto v
  where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and c.coerente is true
    and v.cartella_attuale is not null and v.cartella_attuale not like 'Cestino%' and v.cartella_attuale not like '99 %'
    and c.cartella not like '9%' and c.cartella <> '04 Tributi e contributi/Varie' and c.cartella not like '%/senza anno'
    and c.cartella not like v.cartella_attuale || '/%' and v.cartella_attuale not like c.cartella || '/%';
  get diagnostics n = row_count; return n;
end $function$;
