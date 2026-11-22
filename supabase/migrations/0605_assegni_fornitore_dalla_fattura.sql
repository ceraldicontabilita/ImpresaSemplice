-- 0605: Registro assegni, fornitore preso dalla fattura collegata (22/11/2026)
-- Gli assegni letti dall'estratto della banca non hanno il beneficiario scritto («da recuperare»): l'estratto non lo riporta.
-- Ma 106 dei 567 (136.245,17 €) hanno già la fattura collegata al movimento di banca: il fornitore di quella fattura si può mostrare.
-- Nuova colonna in fondo alla vista: fornitore_fattura (nomi dei fornitori delle fatture collegate al movimento, senza inventare nulla).
do $$
declare d text;
begin
  d := pg_get_viewdef('public.assegni_registro'::regclass, true);
  if d like '%fornitore_fattura%' then return; end if;
  d := replace(d, E'    a.motivo_annullo\n   FROM assegni a',
    E'    a.motivo_annullo,\n    ( SELECT string_agg(DISTINCT s2.denominazione, '', '' ORDER BY s2.denominazione) FROM banca_collegamenti k JOIN fatture f2 ON f2.id = k.fattura_id JOIN soggetti s2 ON s2.id = f2.soggetto_id WHERE k.movimento_id = a.movimento_id AND k.annullato_il IS NULL) AS fornitore_fattura\n   FROM assegni a');
  d := regexp_replace(d, ';\s*$', '');
  execute 'create or replace view public.assegni_registro as ' || d;
  execute 'alter view public.assegni_registro set (security_invoker = true)';
end $$;
