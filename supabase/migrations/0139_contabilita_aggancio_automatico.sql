-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: funzione contabilita_aggancia() + cron «contabilita-aggancia» ogni 5 minuti (idempotente, non cancella niente).
-- 1) collegamento fattura–movimento di banca attivo → riga di Prima Nota Banca (fatture e pagamenti dal 2026; metodo ricavato dalla causale; importo negativo).
-- 2) articolo di fattura con nome IDENTICO a un nome proposto dal ricettario (misure e confezioni tolte) → entra nel dizionario e si associa
--    (deciso_da «automatico: nome identico»); gli ingredienti con lo stesso nome si collegano. I casi dubbi restano al titolare.
-- Primo giro: 13 righe di prima nota, 27 nomi nostri, 37 articoli associati, 209 ingredienti collegati.
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113071759) ──
-- Collegamenti automatici, ripetuti ogni 5 minuti (idempotenti, non cancellano niente):
-- 1) ogni collegamento fattura–movimento di banca attivo diventa riga di Prima Nota Banca (fatture dal 2026 e pagamenti dal 2026: il 2025 non entra nella contabilità 2026);
-- 2) ogni articolo di fattura con nome IDENTICO a un ingrediente delle ricette (senza misure) entra nel dizionario e si associa; i casi dubbi restano alla scelta del titolare.
create or replace function public.contabilita_aggancia() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_pn integer := 0; v_art integer := 0; v_nomi integer := 0; v_ing integer := 0;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;

  insert into public.prima_nota (registro, data, importo, fattura_id, movimento_id, riferimento, metodo, esito, nota, fonte)
  select 'banca', m.data_contabile, -abs(c.importo), c.fattura_id, c.movimento_id, left(m.descrizione, 120),
         case when m.descrizione ~* 'assegno' then 'assegno' when m.descrizione ~* '(^|\s)sdd|addebito diretto' then 'sdd'
              when m.descrizione ~* 'carta|nexi|pos' then 'carta' else 'bonifico' end,
         'riconciliato', 'collegamento fattura–estratto conto (' || c.esito || ')', 'collegamento bancario automatico'
  from public.banca_collegamenti c
  join public.movimenti_banca m on m.id = c.movimento_id
  join public.fatture f on f.id = c.fattura_id
  where c.annullato_il is null and f.data >= date '2026-01-01' and m.data_contabile >= date '2026-01-01' and c.importo is not null
    and not exists (select 1 from public.prima_nota p where p.fattura_id = c.fattura_id and p.movimento_id = c.movimento_id and p.annullato_il is null);
  get diagnostics v_pn = row_count;

  -- dizionario: nome identico (misure e confezioni tolte) a un nome proposto dal ricettario
  create temporary table if not exists _dz on commit drop as select 1 limit 0;
  with ing as (select distinct public.nome_norm(nome_proposto) n, (array_agg(nome_proposto order by nome_proposto))[1] nm from public.ricette_ingredienti where nome_proposto is not null group by 1),
       art as (select af.id, public.nome_norm(regexp_replace(regexp_replace(af.descrizione, '\d+([.,]\d+)?\s*(kg|gr|g|lt|l|ml|cl|pz)\y\.?', '', 'gi'), '\y(kg|gr|g|lt|l|ml|cl)\.?\s*\d+([.,]\d+)?', '', 'gi')) n
               from public.articoli_fornitore af join public.lotti_fornitori lf on lf.soggetto_id = af.soggetto_id and lf.stato = 'merce' where af.stato = 'da_associare'),
       daf as (select distinct i.nm from art a join ing i on i.n = a.n)
  insert into public.nomi_nostri (nome, creato_da)
  select daf.nm, 'automatico: nome identico' from daf where not exists (select 1 from public.nomi_nostri x where public.nome_norm(x.nome) = public.nome_norm(daf.nm));
  get diagnostics v_nomi = row_count;

  with art as (select af.id, public.nome_norm(regexp_replace(regexp_replace(af.descrizione, '\d+([.,]\d+)?\s*(kg|gr|g|lt|l|ml|cl|pz)\y\.?', '', 'gi'), '\y(kg|gr|g|lt|l|ml|cl)\.?\s*\d+([.,]\d+)?', '', 'gi')) n
               from public.articoli_fornitore af join public.lotti_fornitori lf on lf.soggetto_id = af.soggetto_id and lf.stato = 'merce' where af.stato = 'da_associare'),
       uni as (select public.nome_norm(nome) n, (array_agg(id))[1] id from public.nomi_nostri group by 1 having count(*) = 1)
  update public.articoli_fornitore af set stato = 'associato', nome_nostro_id = u.id, deciso_il = now(), deciso_da = 'automatico: nome identico'
  from art a join uni u on u.n = a.n
  where af.id = a.id and af.stato = 'da_associare'
    and exists (select 1 from public.ricette_ingredienti ri where public.nome_norm(ri.nome_proposto) = a.n);
  get diagnostics v_art = row_count;

  update public.ricette_ingredienti ri set nome_nostro_id = nn.id
  from public.nomi_nostri nn
  where ri.nome_nostro_id is null and ri.nome_proposto is not null and public.nome_norm(nn.nome) = public.nome_norm(ri.nome_proposto)
    and exists (select 1 from public.articoli_fornitore af where af.nome_nostro_id = nn.id);
  get diagnostics v_ing = row_count;
  return jsonb_build_object('prima_nota_nuove', v_pn, 'nomi_nostri_nuovi', v_nomi, 'articoli_associati', v_art, 'ingredienti_collegati', v_ing);
end $$;
revoke all on function public.contabilita_aggancia() from public, anon;
grant execute on function public.contabilita_aggancia() to authenticated, service_role;
select cron.schedule('contabilita-aggancia', '*/5 * * * *', 'select public.contabilita_aggancia()');
