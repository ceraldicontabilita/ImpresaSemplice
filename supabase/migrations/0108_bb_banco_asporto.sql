-- Banco da tablet: lettura e consegna (anche parziale) del QR asporto, dietro la sessione del PIN del banco.
create or replace function public.bb_banco_asporto_apri(p_token text, p_codice text) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin perform public.bb_banco_sessione(p_token); return public.bb_asporto_apri(p_codice); end $$;
create or replace function public.bb_banco_asporto_consegna(p_token text, p_codice text, p_consegnate jsonb default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin perform public.bb_banco_sessione(p_token); return public.bb_asporto_consegna(p_codice, p_consegnate); end $$;
revoke all on function public.bb_banco_asporto_apri(text, text), public.bb_banco_asporto_consegna(text, text, jsonb) from public, anon, authenticated;
