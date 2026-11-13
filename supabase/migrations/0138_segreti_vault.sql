-- Funzione segreto(nome): legge dal Vault di Supabase (cifrato), solo ruolo di servizio. I valori NON stanno nel repository:
-- si inseriscono con vault.create_secret(valore, nome). Nel Vault ci sono ANTHROPIC_API_KEY, EMAIL_SMTP_USER, EMAIL_SMTP_PASS.
create or replace function public.segreto(p_nome text) returns text
language sql stable security definer set search_path = '' as $$
  select decrypted_secret from vault.decrypted_secrets where name = p_nome limit 1
$$;
revoke all on function public.segreto(text) from public, anon, authenticated;
grant execute on function public.segreto(text) to service_role;
