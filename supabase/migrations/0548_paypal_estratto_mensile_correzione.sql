-- 0548: correzione di 0547 dopo la prima prova (21/11/2026).
-- 1) L'account di servizio di Google non può creare file su Drive (403 «Service Accounts do not have storage quota»): la funzione `paypal-estratto-pdf`
--    carica con il programma Apps Script del titolare (impostazioni.drive_script_url), come la posta. Quel programma crea sempre un file nuovo:
--    quindi un solo lavoro al mese, il giorno 5 (i dati del mese scorso sono assestati); il lavoro del giorno 10 è disattivato (non cancellato).
--    Una nuova versione su richiesta (`rifai`) crea un secondo file «- aggiornato AAAA-MM-GG»; la vecchia resta su Drive.
-- 2) registra_paypal_estratto_generato: con una nuova versione aggiorna anche la posizione su Drive del documento (la vista Estratti mostra l'ultima).
select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'paypal-estratto-mensile'), schedule := '20 4 5 * *');
select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'paypal-estratto-aggiorna'), active := false);

create or replace function public.registra_paypal_estratto_generato(p_anno integer, p_mese integer, p_sha text, p_nome text, p_dim integer, p_drive_id text, p_movimenti integer)
returns uuid language plpgsql security definer set search_path = '' as $f$
declare v_doc uuid;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'non autorizzato'; end if;
  select documento_id into v_doc from public.paypal_estratti_generati where anno = p_anno and mese = p_mese;
  if v_doc is null then
    select id into v_doc from public.documenti where sha256 = p_sha;
    if v_doc is null then
      insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria, anno_riferimento)
      values (p_sha, 'da_classificare', p_nome, 'application/pdf', p_dim, now(), 'conservato', 'estratto conto PayPal con fatture, fatto dal gestionale (non è il PDF ufficiale)', 'PayPal - estratti con fatture', p_anno)
      returning id into v_doc;
    end if;
    insert into public.paypal_estratti_generati (anno, mese, documento_id, drive_id, movimenti) values (p_anno, p_mese, v_doc, p_drive_id, p_movimenti);
    insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
    select v_doc, p_drive_id, '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR', now()
    where not exists (select 1 from public.documenti_posizioni x where x.documento_id = v_doc and x.drive_id = p_drive_id);
  else
    update public.documenti set sha256 = p_sha, nome_file = p_nome, dimensione = p_dim, letto_il = now() where id = v_doc;
    update public.paypal_estratti_generati set drive_id = p_drive_id, movimenti = p_movimenti, generato_il = now() where anno = p_anno and mese = p_mese;
    update public.documenti_posizioni set drive_id = p_drive_id, visto_il = now() where documento_id = v_doc;
  end if;
  return v_doc;
end $f$;
