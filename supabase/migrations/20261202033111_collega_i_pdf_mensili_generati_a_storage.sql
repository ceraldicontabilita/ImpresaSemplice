alter table public.estratti_mensili_generati alter column drive_id drop not null;
alter table public.paypal_estratti_generati alter column drive_id drop not null;

create function public.registra_estratto_generato_storage(
  p_tipo text, p_anno integer, p_mese integer, p_sha text, p_nome text,
  p_dim integer, p_righe integer, p_sostituisci boolean
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  documento uuid;
  percorso_pdf text;
  categoria_pdf text;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Non autorizzato';
  end if;
  if p_tipo is null or p_tipo not in ('nexi', 'sumup', 'paypal')
     or p_anno is null or p_anno not between 2023 and 2100
     or p_mese is null or p_mese not between 1 and 12
     or p_sha is null or p_sha !~ '^[0-9a-f]{64}$'
     or p_dim is null or p_dim not between 1 and 25000000
     or p_righe is null or p_righe < 0
     or nullif(btrim(p_nome), '') is null then
    raise exception 'Parametri del PDF mensile non validi';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('estratto: ' || p_tipo || '/' || p_anno || '/' || p_mese, 0));
  if p_tipo = 'paypal' then
    select documento_id into documento from public.paypal_estratti_generati
    where anno = p_anno and mese = p_mese;
  else
    select documento_id into documento from public.estratti_mensili_generati
    where tipo = p_tipo and anno = p_anno and mese = p_mese;
  end if;
  if documento is not null and not coalesce(p_sostituisci, false) then
    return documento;
  end if;

  percorso_pdf := 'altri/' || p_sha || '.pdf';
  if not exists (
    select 1 from storage.objects where bucket_id = 'archivio-originali'
      and name = percorso_pdf and metadata->>'size' = p_dim::text
      and metadata->>'mimetype' = 'application/pdf'
  ) then
    raise exception 'PDF non presente nel deposito privato';
  end if;

  categoria_pdf := case p_tipo
    when 'nexi' then 'Carte - estratti con documenti'
    when 'sumup' then 'SumUp - resoconti con accrediti'
    else 'PayPal - estratti con fatture'
  end;

  insert into public.documenti (
    sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria, anno_riferimento
  ) values (
    p_sha, 'da_classificare', p_nome, 'application/pdf', p_dim, now(), 'conservato',
    'PDF mensile ' || p_tipo || ' generato dal gestionale', categoria_pdf, p_anno
  ) on conflict (sha256) do nothing;

  select id into strict documento from public.documenti where sha256 = p_sha and dimensione = p_dim;

  insert into public.documenti_originali_storage (documento_id, stato, priorita, percorso, verificato_il)
  values (documento, 'verificato', 0, percorso_pdf, now())
  on conflict (documento_id) do update
    set stato = 'verificato', percorso = excluded.percorso, verificato_il = excluded.verificato_il,
        motivo = null, preso_il = null
    where documenti_originali_storage.stato <> 'verificato';

  if p_tipo = 'paypal' then
    insert into public.paypal_estratti_generati (anno, mese, documento_id, movimenti)
    values (p_anno, p_mese, documento, p_righe)
    on conflict (anno, mese) do update
      set documento_id = excluded.documento_id, drive_id = null, movimenti = excluded.movimenti, generato_il = now();
  else
    insert into public.estratti_mensili_generati (tipo, anno, mese, documento_id, righe)
    values (p_tipo, p_anno, p_mese, documento, p_righe)
    on conflict (tipo, anno, mese) do update
      set documento_id = excluded.documento_id, drive_id = null, righe = excluded.righe, generato_il = now();
  end if;
  return documento;
end
$$;

revoke execute on function public.registra_estratto_generato_storage(text, integer, integer, text, text, integer, integer, boolean)
  from public, anon, authenticated;
grant execute on function public.registra_estratto_generato_storage(text, integer, integer, text, text, integer, integer, boolean)
  to service_role;
