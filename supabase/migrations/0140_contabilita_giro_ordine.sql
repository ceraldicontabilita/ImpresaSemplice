-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: contabilita_giro() = prima_nota_da_report() poi contabilita_aggancia(); cron «contabilita-giro» ogni 10 minuti
-- (sostituisce «contabilita-aggancia»). Annullati con motivo i 9 doppioni creati dal giro automatico prima della rilettura del rapporto.
-- Il rapporto «Fatture ricevute 2026» non veniva più riletto dopo il 12/11: 172 fatture pagate secondo il titolare non erano in prima nota (194 scarti «fattura non ancora letta»).
-- Rilanciato: +180 righe di prima nota; le fatture 2026 senza pagamento registrato passano da 252 a 82.
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113071930) ──
-- Ordine fisso dei collegamenti automatici: prima il rapporto del titolare (prima_nota_da_report, idempotente, riprende anche le fatture non ancora lette al giro precedente),
-- poi i collegamenti bancari nuovi (contabilita_aggancia). Così una stessa fattura non entra due volte in prima nota.
-- Annullati (con motivo, niente cancellato) i 9 doppioni creati il 13/11/2026 dal giro automatico quando il rapporto non era ancora stato riletto.
update public.prima_nota p set annullato_il = now(), annullato_motivo = 'doppione: la stessa fattura e lo stesso movimento sono già nella riga del rapporto del titolare'
where p.annullato_il is null and p.fonte = 'collegamento bancario automatico'
  and exists (select 1 from public.prima_nota q where q.id <> p.id and q.annullato_il is null and q.fattura_id = p.fattura_id and q.movimento_id = p.movimento_id and q.fonte <> p.fonte);

create or replace function public.contabilita_giro() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a record; b jsonb;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into a from public.prima_nota_da_report();
  b := public.contabilita_aggancia();
  return jsonb_build_object('rapporto_righe_nuove', a.righe_prima_nota, 'scarti_aperti', a.scarti_aperti) || b;
end $$;
revoke all on function public.contabilita_giro() from public, anon;
grant execute on function public.contabilita_giro() to authenticated, service_role;

select cron.unschedule('contabilita-aggancia');
select cron.schedule('contabilita-giro', '*/10 * * * *', 'select public.contabilita_giro()');
