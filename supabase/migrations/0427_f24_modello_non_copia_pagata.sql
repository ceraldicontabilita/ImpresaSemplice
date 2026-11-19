-- Il lettore dei modelli F24 non prende più per modello la copia di un F24 già pagato (titolare, 19/11/2026)
-- carica_f24_modello(): se il testo ha «COPIA PER IL SOGGETTO CHE EFFETTUA IL VERSAMENTO» e la riga con la data
-- e i codici della banca (8 cifre staccate + ABI + CAB), è un F24 pagato allo sportello: lo passa a
-- carica_f24_sportello() e non scrive niente in f24_modelli.
-- La sola scritta «COPIA PER IL SOGGETTO…» non basta: 16 modelli veri da pagare ce l'hanno (è stampata sul modulo vuoto).
-- Già applicato sul database (migrazione f24_modello_non_copia_pagata).

do $do$
declare v_def text; v_old text := '  v_mod := public.analizza_f24_modello(t);';
begin
  select pg_get_functiondef(p.oid) into v_def from pg_proc p
   where p.proname = 'carica_f24_modello' and p.pronamespace = 'public'::regnamespace;
  if v_def like '%F24 già pagato, non è un modello%' then return; end if;
  if v_def not like '%' || v_old || '%' then raise exception 'carica_f24_modello: punto atteso non trovato'; end if;
  v_def := replace(v_def, v_old,
    '  -- la copia per chi versa con la data e i codici della banca è un F24 già pagato, non un modello da pagare' || chr(10) ||
    '  if t ~ ''COPIA PER IL SOGGETTO CHE EFFETTUA IL VERSAMENTO'' and t ~ ''\n(?:\d ){7}\d \d{5} \d{5}'' then' || chr(10) ||
    '    return ''F24 già pagato, non è un modello: '' || public.carica_f24_sportello(p_documento);' || chr(10) ||
    '  end if;' || chr(10) || v_old);
  execute v_def;
end
$do$;
