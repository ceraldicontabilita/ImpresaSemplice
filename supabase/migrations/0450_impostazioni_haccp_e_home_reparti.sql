-- 0450: pagine «Impostazioni HACCP» e «Home reparti» (19/11/2026).
-- Solo conteggi veri dalle tabelle che già esistono, in sola lettura. Nessun valore inventato:
--   i punti di controllo HACCP sono 0 e le soglie vanno scritte dal titolare con la loro fonte (nella pagina HACCP);
--   i reparti (pasticceria, rosticceria, bar) non esistono ancora come dato nelle produzioni: la pagina lo dice.
-- Nessun drop, nessuna cancellazione.

create or replace view public.lotti_haccp_stato with (security_invoker = true) as
with reg as (select codice, misura from public.haccp_registri),
pt as (select p.*, coalesce(p.misura, r.misura) as misura_eff from public.haccp_punti p join reg r on r.codice = p.registro where p.attivo)
select * from (
  select 'impostazioni'::text as pagina, 1 as ordine, 'HACCP'::text as area, 'Registri HACCP'::text as voce,
         (select count(*) from reg) as valore, 'ok'::text as stato, 'I registri previsti (temperature, sanificazione, cottura, olio, reclami…).'::text as nota, 's15/haccp'::text as vai
  union all select 'impostazioni', 2, 'HACCP', 'Registri senza nessun punto di controllo',
         (select count(*) from reg where not exists (select 1 from pt where pt.registro = reg.codice)),
         case when (select count(*) from reg where not exists (select 1 from pt where pt.registro = reg.codice)) = 0 then 'ok' else 'attenzione' end,
         'Un registro senza punti non si può compilare: frigoriferi, congelatori e altri punti vanno aggiunti nella pagina HACCP.', 's15/haccp'
  union all select 'impostazioni', 3, 'HACCP', 'Punti di controllo attivi', (select count(*) from pt), case when (select count(*) from pt) = 0 then 'attenzione' else 'ok' end,
         'Nessun punto è stato inserito: i nomi dei frigoriferi li scrive il titolare.', 's15/haccp'
  union all select 'impostazioni', 4, 'HACCP', 'Punti a temperatura senza soglia', (select count(*) from pt where pt.misura_eff = 'temperatura' and pt.soglia_min is null and pt.soglia_max is null),
         case when (select count(*) from pt where pt.misura_eff = 'temperatura' and pt.soglia_min is null and pt.soglia_max is null) = 0 then 'ok' else 'attenzione' end,
         'La soglia si scrive con la sua fonte (legge o piano HACCP aziendale): non la invento io.', 's15/haccp'
  union all select 'impostazioni', 5, 'HACCP', 'Registrazioni fatte', (select count(*) from public.haccp_registrazioni), 'ok', null, 's15/haccp'
  union all select 'impostazioni', 10, 'Scorte', 'Scorte minime impostate', (select count(*) from public.scorte_minime), case when (select count(*) from public.scorte_minime) = 0 then 'attenzione' else 'ok' end,
         'Sono le soglie di riordino: prodotto, fornitore e quantità minima, scelti dal titolare.', 's14/scorte'
  union all select 'impostazioni', 20, 'Nomi e ricette', 'Ingredienti di ricette senza nome nostro', (select count(*) from public.ricette_ingredienti where nome_nostro_id is null),
         case when (select count(*) from public.ricette_ingredienti where nome_nostro_id is null) = 0 then 'ok' else 'attenzione' end,
         'Su ' || (select count(*) from public.ricette_ingredienti)::text || ' righe di ricette. Senza nome nostro non si scarica il magazzino.', 's14/ricette'
  union all select 'impostazioni', 21, 'Nomi e ricette', 'Articoli del magazzino senza nome nostro', (select count(*) from public.magazzino_articoli where nome_nostro_id is null),
         case when (select count(*) from public.magazzino_articoli where nome_nostro_id is null) = 0 then 'ok' else 'attenzione' end,
         'Su ' || (select count(*) from public.magazzino_articoli)::text || ' articoli.', 's14/associa'
  union all select 'home', 1, 'Oggi', 'Da prendere in magazzino', (select count(*) from public.lavagna_magazzino where stato = 'da_prendere'), 'ok', 'Richieste scritte sulla lavagna e non ancora prese.', 's14/lavagna'
  union all select 'home', 2, 'Oggi', 'Produzioni di oggi', (select count(*) from public.produzioni where data_produzione = (now() at time zone 'Europe/Rome')::date), 'ok', null, 's14/produzione'
  union all select 'home', 3, 'Oggi', 'Registrazioni HACCP di oggi', (select count(*) from public.haccp_registrazioni where (misurata_il at time zone 'Europe/Rome')::date = (now() at time zone 'Europe/Rome')::date), 'ok', null, 's15/haccp'
  union all select 'home', 4, 'Oggi', 'Anomalie HACCP aperte', (select count(*) from public.haccp_anomalie where chiusa_il is null),
         case when (select count(*) from public.haccp_anomalie where chiusa_il is null) = 0 then 'ok' else 'attenzione' end, 'Una anomalia si chiude con l''azione correttiva e la verifica.', 's15/haccp'
) t;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'HACCP: nessun punto di controllo inserito (19/11/2026)',
$t$Nel database ci sono 14 registri HACCP (temperature, sanificazione, cottura, olio, reclami…) ma 0 punti di controllo e 0 registrazioni. Senza punti non si può compilare nessun registro.
Domanda: quali sono i frigoriferi, i congelatori e le altre attrezzature da controllare (nome e dove si trovano)? E con quale fonte vanno scritte le soglie di temperatura (legge o piano HACCP dell'azienda)? Si inseriscono nella pagina HACCP; io non invento né nomi né soglie.
Anche le produzioni non hanno il reparto (pasticceria, rosticceria, bar): serve per la pagina «Home reparti». Vuoi che lo aggiunga?$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'HACCP: nessun punto di controllo inserito%');
