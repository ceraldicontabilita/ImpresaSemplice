-- STATO 22/11/2026: applicati al database a pezzi (colonna sparito_il = «drive_inventario_colonna_sparito», tre viste = «inventario_viste_senza_file_spariti»).
-- Restano da applicare le tre funzioni, i due lavori pianificati e la fonte in fonti_dati. Il connettore si è bloccato (domanda senza risposta) sulla versione con un update senza where:
-- ora l'update ha un where.
-- 0622: l'inventario di Drive si rifà da solo quando finisce il giro delle copie doppie (titolare 22/11/2026: «quando finisce rifai l'inventario di Drive»).
-- Un nuovo giro riguarda tutte le cartelle già note: la funzione drive-inventario aggiorna le righe riviste (visto_il, nome, md5, percorso)
-- e a fine giro i file che non si sono più visti in una cartella riletta con successo sono segnati «sparito_il» (nessuna riga si cancella).
-- Le tre viste che leggono l'inventario (da_portare_dentro, altri_da_leggere, p7m_da_estrarre) ignorano i file sparito_il.
alter table public.drive_inventario add column if not exists sparito_il timestamptz;

create or replace view public.da_portare_dentro with (security_invoker = true) as
 SELECT drive_id, parent_id, radice, nome, percorso
   FROM public.drive_inventario i
  WHERE ((NOT e_cartella) AND (sparito_il IS NULL) AND (spostato_il IS NULL) AND (NOT (EXISTS ( SELECT 1 FROM public.drive_pdf x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_file x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_altri x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_immagini x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.documenti_posizioni x WHERE (x.drive_id = i.drive_id)))));

create or replace view public.altri_da_leggere with (security_invoker = true) as
 SELECT drive_id, nome, dimensione,
        CASE WHEN (lower(nome) ~~ '%.eml'::text) THEN 'eml'::text WHEN (lower(nome) ~~ '%.csv'::text) THEN 'csv'::text
             WHEN (lower(nome) ~~ '%.docx'::text) THEN 'docx'::text WHEN (lower(nome) ~~ '%.txt'::text) THEN 'txt'::text ELSE 'excel'::text END AS tipo
   FROM public.drive_inventario i
  WHERE ((NOT e_cartella) AND (sparito_il IS NULL) AND (lower(nome) ~ '\.(eml|xlsx|xls|xlsm|csv|docx|txt)$'::text) AND (dimensione <= 5000000)
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_pdf x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_file x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_altri x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_immagini x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.documenti_posizioni x WHERE (x.drive_id = i.drive_id))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.altri_errori e WHERE ((e.drive_id = i.drive_id) AND (e.tentativi >= 3))))));

create or replace view public.p7m_da_estrarre with (security_invoker = true) as
 SELECT drive_id, nome, dimensione
   FROM public.drive_inventario i
  WHERE ((NOT e_cartella) AND (sparito_il IS NULL) AND (lower(nome) ~~ '%.p7m'::text)
    AND (NOT (EXISTS ( SELECT 1 FROM public.drive_file f WHERE (lower(f.nome) = replace(lower(i.nome), '.p7m'::text, ''::text)))))
    AND (NOT (EXISTS ( SELECT 1 FROM public.p7m_estratti e WHERE (e.drive_id = i.drive_id)))));

-- avvia un nuovo giro: tutte le cartelle note tornano «da_vedere»
create or replace function public.drive_inventario_rifai() returns text
language plpgsql security definer set search_path = public as $fn$
declare v_n integer; v_corso text;
begin
  select valore into v_corso from public.impostazioni where chiave = 'drive_inventario_giro_inizio';
  if coalesce(v_corso, '') <> '' then return 'giro già in corso dal ' || v_corso; end if;
  insert into public.impostazioni(chiave, valore) values ('drive_inventario_giro_inizio', now()::text)
    on conflict (chiave) do update set valore = excluded.valore;
  update public.drive_inventario_cartelle set stato = 'da_vedere', errore = null where stato is distinct from 'da_vedere';
  get diagnostics v_n = row_count;
  perform cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-giro'), active := true);
  return format('inventario da rifare: %s cartelle da rivedere', v_n);
end $fn$;

-- chiamata ogni minuto dal lavoro «drive-inventario-giro»: un passo, e a fine giro segna i file spariti
create or replace function public.drive_inventario_giro() returns text
language plpgsql security definer set search_path = public as $fn$
declare v_inizio timestamptz; v_testo text; v_da_vedere integer; v_marcati integer; v_errori integer; v_vecchi integer;
begin
  select valore into v_testo from public.impostazioni where chiave = 'drive_inventario_giro_inizio';
  if coalesce(v_testo, '') = '' then
    perform cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-giro'), active := false);
    return 'nessun giro in corso';
  end if;
  v_inizio := v_testo::timestamptz;
  select count(*) into v_da_vedere from public.drive_inventario_cartelle where stato = 'da_vedere';
  if v_da_vedere > 0 then
    perform public.avvia_inventario('passo', null, 60);
    return format('passo: %s cartelle ancora da vedere', v_da_vedere);
  end if;
  update public.drive_inventario i set sparito_il = now()
   where i.sparito_il is null and i.visto_il < v_inizio
     and exists (select 1 from public.drive_inventario_cartelle c where c.drive_id = i.parent_id and c.stato = 'fatto' and c.visto_il >= v_inizio);
  get diagnostics v_marcati = row_count;
  select count(*) into v_errori from public.drive_inventario_cartelle where stato = 'errore';
  select count(*) into v_vecchi from public.drive_inventario where sparito_il is null and visto_il < v_inizio;
  insert into public.impostazioni(chiave, valore)
    values ('drive_inventario_ultimo_giro', format('%s: file spariti segnati %s; cartelle con errore %s; file non rivisti ma non segnati %s', now()::date, v_marcati, v_errori, v_vecchi))
    on conflict (chiave) do update set valore = excluded.valore;
  update public.impostazioni set valore = '' where chiave = 'drive_inventario_giro_inizio';
  perform cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-giro'), active := false);
  return format('giro finito: spariti %s, cartelle con errore %s, non rivisti %s', v_marcati, v_errori, v_vecchi);
end $fn$;

-- parte da sola quando la coda delle copie doppie è vuota, una volta sola
create or replace function public.drive_inventario_dopo_copie() returns text
language plpgsql security definer set search_path = public as $fn$
declare v_r text;
begin
  if exists (select 1 from public.drive_copie_da_cestinare where cestinato_il is null and esito is null) then return 'copie ancora in coda'; end if;
  v_r := public.drive_inventario_rifai();
  perform cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-dopo-copie'), active := false);
  return v_r;
end $fn$;

select cron.schedule('drive-inventario-giro', '* * * * *', $$select public.drive_inventario_giro()$$);
select cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-giro'), active := false);
select cron.schedule('drive-inventario-dopo-copie', '*/5 * * * *', $$select public.drive_inventario_dopo_copie()$$);

insert into public.fonti_dati(chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('inventario_drive', 'Documenti e Drive', 'Inventario dei file di Drive',
  'Elenco dei file e delle cartelle di ImpresaSemplice letto da Drive in sola lettura (funzione drive-inventario).',
  'tutte le cartelle note',
  'Elenco di Drive (nome, md5, dimensione, cartella): mai il contenuto. I file non più visti in una cartella riletta sono segnati sparito_il.',
  array['drive-inventario-giro', 'drive-inventario-dopo-copie'],
  'drive_inventario, drive_inventario_cartelle',
  'da_portare_dentro, altri_da_leggere, p7m_da_estrarre',
  'nessuna',
  'Un file dell''inventario è collegato a un documento quando il suo drive_id è in documenti_posizioni. Ultimo giro: impostazione drive_inventario_ultimo_giro.')
on conflict (chiave) do update set arriva_da = excluded.arriva_da, si_legge_da = excluded.si_legge_da, tabelle = excluded.tabelle,
  viste = excluded.viste, pagine = excluded.pagine, associazione = excluded.associazione, aggiornato_il = now();
