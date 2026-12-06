-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto. Qui sotto c'è il SQL della sola 0145; le altre tre hanno già un file proprio
-- (0146_dizionario_proposte_materializzata.sql, 0147_dizionario_proposte_senza_imballaggi.sql, 0148_produzioni_schede.sql) e coincidono con il database.
-- Applicate il 13/11/2026:
-- 0145/0146/0147: dizionario_proposte più veloce (CTE materializzate: prima andava in timeout), nomi composti senza imballaggi («Zucchero di canna», non «Zucchero in sacchetti»).
-- 0148: vista produzioni_schede (allergeni, additivi e schede mancanti per produzione).
-- 0144_schede_tecniche.sql è il testo completo delle schede tecniche (tabella, RPC, viste, ricetta_allergeni_proposti con le schede).
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113073935, nome 0145_dizionario_proposte_veloce) ──
create or replace view public.dizionario_proposte with (security_invoker = true) as
with nomi as (
  select public.nome_norm(nome) n, nome, array(select distinct left(w, 5) from unnest(public.parole_prodotto(nome)) w where length(w) > 2) st
  from (select distinct nome_proposto nome from public.ricette_ingredienti where nome_proposto is not null union select nome from public.nomi_nostri) u),
art as (
  select af.id, af.soggetto_id, af.descrizione, af.righe, af.ultima_data,
         array(select distinct left(w, 5) from unnest(public.parole_prodotto(af.descrizione)) w where length(w) > 2) st,
         lower(translate(af.descrizione, 'àèéìòù’''', 'aeeiou  ')) d
  from public.articoli_fornitore af join public.lotti_fornitori lf on lf.soggetto_id = af.soggetto_id and lf.stato = 'merce' where af.stato = 'da_associare'),
cand as (
  select a.id, a.soggetto_id, a.descrizione, a.righe, a.ultima_data, n.nome, cardinality(n.st) termini, n.st nst, a.d
  from art a join nomi n on n.st <@ a.st and cardinality(n.st) > 0),
deriv as (
  select c.id, c.soggetto_id, c.descrizione, c.righe, c.ultima_data,
         initcap(m[1]) || ' ' || m[2] || ' ' || m[3] nome, c.termini + 1 termini, true derivata
  from cand c cross join lateral regexp_match(c.d, '([a-z]{3,})\s+(a|di|da|al|alla|allo|in|con|d)\s+([a-z]{3,})') m
  where cardinality(c.nst) = 1 and m is not null and c.nst[1] = left(m[1], 5) and m[3] !~ '^(kg|gr|lt|ml|cl|pz|conf|cf|ct|crt|sfuso|sfusa)$'),
tutti as (
  select id, soggetto_id, descrizione, righe, ultima_data, nome, termini, false as derivata from cand
  union all select id, soggetto_id, descrizione, righe, ultima_data, nome, termini, derivata from deriv),
ok as (
  select t.* from tutti t where not exists (select 1 from public.dizionario_scartate s where s.articolo_id = t.id and s.nome_norm = public.nome_norm(t.nome))),
ord as (select o.*, row_number() over (partition by o.id order by o.termini desc, o.derivata desc, length(o.nome) desc) rn from ok o)
select o.id as articolo_id, o.soggetto_id, o.descrizione, o.righe, o.ultima_data, o.nome as nome_proposto, o.termini, false as sicura, o.derivata
from ord o where o.rn = 1;
