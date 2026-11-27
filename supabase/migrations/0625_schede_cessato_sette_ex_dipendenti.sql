-- 0625: schede «cessato» per i 7 ex dipendenti 2011-2020 che comparivano negli stipendi ma non in dipendenti (sì del titolare, 22/11/2026, promemoria 114).
-- Il codice fiscale è quello trovato nei documenti che nominano la persona e le cui prime sei lettere corrispondono a cognome e nome
-- secondo la regola del codice fiscale (per esempio TRM GPP = TRAMONTANO GIUSEPPE); per ognuno ce n'è uno solo con quelle lettere.
-- Nessuna data di cessazione: non letta. attivo = false (origine «documenti»). Poi si compila dipendente_id nelle 5 tabelle degli stipendi (vedi 0623).
insert into public.dipendenti (nominativo, codice_fiscale, attivo, origine)
select v.nominativo, v.cf, false, 'documenti'
  from (values
    ('AURIGEMMA VINCENZO', 'RGMVCN62A01F839H'),
    ('CICCO ANTONIO', 'CCCNTN52P26F839F'),
    ('DEL DEO IVAN', 'DLDVNI88E19F839Y'),
    ('DELL''AQUILA MARIAGRAZIA', 'DLLMGR96E69F839V'),
    ('GALLO ALBERTO', 'GLLLRT65H25F839M'),
    ('TRAMONTANO GIUSEPPE', 'TRMGPP98D07F839S'),
    ('VITIELLO JESSICA', 'VTLJSC89B51F839H')) as v(nominativo, cf)
 where not exists (select 1 from public.dipendenti d where upper(trim(d.nominativo)) = v.nominativo or d.codice_fiscale = v.cf);

update public.partitario_stipendi set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.pagamenti_riferimenti set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.cedolini_storici_drive set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.prima_nota_excel_mensile set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.prima_nota_excel_pagamenti set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;

update public.promemoria_titolare set stato = 'chiuso', dettaglio = dettaglio || ' | 22/11/2026: risposta del titolare «sì crea le schede cessato». Create 7 schede «cessato» con il codice fiscale trovato nei documenti (lettere coerenti col nome); righe collegate.' where id = 114 and stato <> 'chiuso';
