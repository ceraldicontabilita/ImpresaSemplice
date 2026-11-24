-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114095619): applicata ma non salvata nel repository quando fu eseguita.
do $mig$
declare
  d text := pg_get_functiondef('public.classifica_testo(text,text)'::regprocedure);
  marcatore text := $m$    when p_testo ~ 'Estratto conto DM$m$;
  nuove text := $r$    -- quinto giro (14/11/2026)
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'CONTRATTO A TEMPO (DETERMINATO|INDETERMINATO)' then 'Personale - contratti'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'DOCUMENTO RIEPILOGATIVO PER IL CREDITO D.IMPOSTA' then 'POS e pagamenti elettronici'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'PROSPETTO ORGANICO|PROSPETTO CALCOLO I\.N\.A\.I\.L' then 'Personale - prospetti paghe'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Product information' and regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Numero Articolo' then 'Lotti - schede tecniche'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Oggetto: Quietanza di Pagamento' and p_testo ~ 'POL\.MUN' then 'Verbali e sanzioni'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'DELEGA IRREVOCABILE' and regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'F ?2 ?4' then 'F24'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^Da presentare entro il [0-9/]+ M ?od\. F ?2 ?4' then 'F24'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^N\. rata: \d+ ?/ ?\d+ Scadenza rata' then 'F24'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'RICEVUTA Milano, \d\d/\d\d/\d{4} Vi informiamo che è stata disposta' then 'Banca - bonifici e contabili'
    when regexp_replace(left(p_testo, 300), '\s+', ' ', 'g') ~* '^COMUNE DI MONDRAGONE' then 'File personali - Michele Ceraldi'
$r$;
begin
  if position(marcatore in d) = 0 then raise exception 'marcatore non trovato'; end if;
  if position('quinto giro' in d) > 0 then raise exception 'già applicato'; end if;
  execute replace(d, marcatore, nuove || marcatore);
end $mig$;