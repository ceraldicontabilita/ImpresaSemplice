-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114084712): applicata ma non salvata nel repository quando fu eseguita.
-- Quarto giro di riconoscimento, confermato dal titolare il 14/11/2026: solo i gruppi chiari della tabella
-- (registri dei corrispettivi, bollette, contenzioso, comunicazioni AdE, modelli «B…», schede tecniche, contratti di lavoro).
do $$
declare v text; marker text := E'    when p_testo ~ ''Estratto conto DM';
begin
  v := pg_get_functiondef('public.classifica_testo(text,text)'::regprocedure);
  if position(marker in v) = 0 then raise exception 'marcatore non trovato'; end if;
  v := replace(v, marker,
E'    -- quarto giro (14/11/2026)\n'
|| E'    when p_testo ~ ''^REGISTRO DEI CORRISPETTIVI'' then ''Contabilità - registri''\n'
|| E'    when left(p_testo, 300) ~ ''rif\\. bolletta|^Codice Fiscale Partita IVA N° Cliente'' then ''Utenze''\n'
|| E'    when left(p_testo, 300) ~* ''Giudice di Pace|TRIBUNALE DI NAPOLI|COMMISSIONE TRIBUTARIA|POLIZIA MUNICIPALE UFFICIO CONTRAVVENZ'' then ''Verbali e sanzioni''\n'
|| E'    when p_testo ~ ''^Richiesta di assistenza per '' then ''Avvisi bonari e comunicazioni AdE''\n'
|| E'    when p_testo ~ ''^genzia ntrate B\\d{16}|^B\\d{16} \\d{7} '' then ''F24''\n'
|| E'    when p_testo ~ ''^SCHEDA TECNICA PRODOTTO'' then ''Lotti - schede tecniche''\n'
|| E'    when p_testo ~* ''^CONTRATTO INDIVIDUALE DI LAVORO'' then ''Personale - contratti''\n'
|| marker);
  execute v;
end $$;