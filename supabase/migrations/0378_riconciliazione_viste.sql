-- 0378: pagine «Riconciliazione: stipendi» e «Riconciliazione: documenti» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione. Solo letture.
-- 1) collegamenti_riepilogo: quanti collegamenti ci sono tra movimenti, documenti, F24, fatture e prima nota, per tipo e relazione.
-- 2) attese_documentali_elenco: i documenti che ci aspettiamo (quietanze, F24, 770…) con l'esito della ricerca (trovato come candidato, non trovato, da chiedere)
--    e i file Drive dei candidati.
create or replace view public.collegamenti_riepilogo with (security_invoker = true) as
select da_tipo, a_tipo, relazione, count(*) as n
  from public.collegamenti
 group by da_tipo, a_tipo, relazione;

create or replace view public.attese_documentali_elenco with (security_invoker = true) as
select a.id, a.famiglia, a.periodo, a.attesa, a.esito, a.note, coalesce(cardinality(a.candidati), 0) as n_candidati,
       coalesce((select array_agg(x.drive_id order by c.ord) from unnest(a.candidati) with ordinality c(id, ord)
                  join lateral (select p.drive_id from public.documenti_posizioni p where p.documento_id = c.id order by p.id limit 1) x on true), '{}'::text[]) as drive_ids
  from public.attese_documentali a;
