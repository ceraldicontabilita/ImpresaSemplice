-- Tabelle del riordino create con query dirette: stessa protezione delle altre (solo utenti ammessi, in sola lettura).
-- Da applicare: la prima applicazione del 15/11/2026 è rimasta in attesa della conferma del titolare.
do $$
declare t text;
begin
  foreach t in array array['assicurazioni_pagamenti','atti_riscossione','compensazioni_controllo','f24_codice_atto','f24_copie','f24_ricevute_link','fatture_pdf_copie','iva_credito_catena','iva_liquidazioni_versamenti','preventivi_pagamenti','prima_nota_prove','regole_compensazione'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists lettura_ammessi on public.%I', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;
-- Viste che leggevano con i diritti del proprietario: ora seguono le regole di chi legge.
alter view public.attese_mancanti set (security_invoker = true);
alter view public.cedolini_elenco set (security_invoker = true);
alter view public.f24_righe_uniche set (security_invoker = true);
alter view public.f24_unici set (security_invoker = true);
alter view public.mappa_documenti_drive set (security_invoker = true);
alter view public.sumup_coerenza_mesi set (security_invoker = true);
alter view public.sumup_versamenti_coerenza set (security_invoker = true);
revoke all on public.attese_mancanti, public.cedolini_elenco, public.f24_righe_uniche, public.f24_unici, public.mappa_documenti_drive, public.sumup_coerenza_mesi, public.sumup_versamenti_coerenza from anon;
