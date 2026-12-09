-- Import dell'elenco "Fatture ricevute" esportato dalla Consultazione AdE (titolare, 09/12/2026).
-- Unico scrittore di cassetto_fatture_ricevute: inserisce le righe nuove per sdi_id, non tocca quelle già presenti.
-- Chiamata solo dalla funzione edge cassetto-ricevute (ruolo di servizio).
create or replace function public.cassetto_ricevute_importa(p_righe jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inserite integer;
begin
  if jsonb_typeof(p_righe) <> 'array' then
    raise exception 'p_righe deve essere un elenco';
  end if;
  insert into public.cassetto_fatture_ricevute
    (sdi_id, data_emissione, data_ricezione, fornitore, piva_fornitore, numero, tipo_documento, imponibile, imposta, noleggio)
  select trim(r.sdi_id), r.data_emissione, r.data_ricezione, trim(r.fornitore), nullif(trim(r.piva_fornitore), ''),
         trim(r.numero), nullif(trim(r.tipo_documento), ''), r.imponibile, r.imposta, coalesce(r.noleggio, false)
  from jsonb_to_recordset(p_righe) as r(
    sdi_id text, data_emissione date, data_ricezione date, fornitore text, piva_fornitore text,
    numero text, tipo_documento text, imponibile numeric, imposta numeric, noleggio boolean)
  where nullif(trim(r.sdi_id), '') is not null
  on conflict (sdi_id) do nothing;
  get diagnostics v_inserite = row_count;
  return jsonb_build_object('ricevute', jsonb_array_length(p_righe), 'inserite', v_inserite);
end;
$$;

revoke all on function public.cassetto_ricevute_importa(jsonb) from public, anon, authenticated;
grant execute on function public.cassetto_ricevute_importa(jsonb) to service_role;
