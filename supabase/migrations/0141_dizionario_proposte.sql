-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: vista dizionario_proposte (articoli non associati dei fornitori «merce» e nome del ricettario più specifico i cui termini compaiono tutti
-- nella descrizione; 1.766 proposte in 142 nomi) e RPC dizionario_conferma(nome, articoli[]) (crea il nome nostro se manca, associa, collega gli ingredienti).
-- Pagina: Lotti › Fornitori e dizionario › Proposte. Non si decide in automatico: conferma del titolare (es. «PASTA NIDI SEMOLA» non è semola).
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113071951) ──
-- Proposte del dizionario: per ogni articolo di fattura NON associato (fornitori «merce»), il nome nostro più specifico i cui termini compaiono tutti nella descrizione.
-- Un termine conta se le prime 5 lettere coincidono (nocciola/nocciole). Si propone, non si decide: la conferma è del titolare.
create or replace view public.dizionario_proposte with (security_invoker = true) as
with nomi as (
  select n, nome, array_agg(distinct left(w, 5)) st from (
    select public.nome_norm(nome) n, nome, w from (select nome, unnest(regexp_split_to_array(lower(translate(nome, 'àèéìòù’''', 'aeeiou  ')), '[^a-z0-9]+')) w from (
      select distinct nome_proposto nome from public.ricette_ingredienti where nome_proposto is not null
      union select nome from public.nomi_nostri) u) t where length(w) > 2 and w not in ('con', 'del', 'dei', 'per', 'alla', 'allo', 'agli', 'dell', 'nel')
  ) x group by n, nome),
art as (
  select af.id, af.soggetto_id, af.descrizione, af.righe, af.ultima_data,
         array(select distinct left(w, 5) from unnest(regexp_split_to_array(lower(translate(af.descrizione, 'àèéìòù’''', 'aeeiou  ')), '[^a-z0-9]+')) w where length(w) > 2) st
  from public.articoli_fornitore af join public.lotti_fornitori lf on lf.soggetto_id = af.soggetto_id and lf.stato = 'merce'
  where af.stato = 'da_associare'),
cand as (
  select a.id, a.soggetto_id, a.descrizione, a.righe, a.ultima_data, n.nome, cardinality(n.st) termini,
         row_number() over (partition by a.id order by cardinality(n.st) desc, length(n.nome) desc) rn,
         count(*) over (partition by a.id, cardinality(n.st)) pari
  from art a join nomi n on n.st <@ a.st and cardinality(n.st) > 0)
select c.id as articolo_id, c.soggetto_id, c.descrizione, c.righe, c.ultima_data, c.nome as nome_proposto, c.termini,
       (c.termini >= 2 or c.pari = 1) and c.pari = 1 as sicura
from cand c where c.rn = 1;
grant select on public.dizionario_proposte to authenticated;
revoke all on public.dizionario_proposte from anon;

-- Conferma di un gruppo di articoli per un nome: crea il nome nostro se manca e associa. Solo ammessi.
create or replace function public.dizionario_conferma(p_nome text, p_articoli uuid[]) returns integer
language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_n integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_nome, '')) = '' then raise exception 'manca il nome'; end if;
  select id into v_id from public.nomi_nostri where public.nome_norm(nome) = public.nome_norm(p_nome) order by creato_il limit 1;
  if v_id is null then insert into public.nomi_nostri (nome, creato_da) values (btrim(p_nome), auth.jwt()->>'email') returning id into v_id; end if;
  update public.articoli_fornitore set stato = 'associato', nome_nostro_id = v_id, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = any (p_articoli) and stato = 'da_associare';
  get diagnostics v_n = row_count;
  update public.ricette_ingredienti set nome_nostro_id = v_id where nome_nostro_id is null and public.nome_norm(nome_proposto) = public.nome_norm(p_nome);
  return v_n;
end $$;
revoke all on function public.dizionario_conferma(text, uuid[]) from public, anon;
grant execute on function public.dizionario_conferma(text, uuid[]) to authenticated;
