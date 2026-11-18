-- 0314: chiusura di una falla di riservatezza (18/11/2026). Con la sola chiave pubblica del sito (ruolo «anon», senza accesso con email e password)
-- si leggevano: 9 viste senza security_invoker (saldi degli stipendi, elenco dei cedolini, F24, costi delle ricette, SumUp, mappa dei documenti,
-- attese documentali) e 13 tabelle senza RLS (pagamenti assicurazioni e preventivi, atti di riscossione, compensazioni, IVA, copie F24 e fatture,
-- prove della prima nota, regole di compensazione, una tabella di copia).
-- Prova prima della correzione: ruolo anon, 1.362 righe di partitario_stipendi_saldo, 648 cedolini, 699 F24, 1.821 righe di costi ricette.
-- Correzione, senza revoche: (1) le 9 viste passano a security_invoker (leggono con i permessi di chi le chiama);
-- (2) le 13 tabelle attivano la RLS con la regola «lettura_ammessi» (legge solo chi è in utenti_ammessi);
-- (3) le 3 tabelle che le viste leggono e che avevano RLS senza regole di lettura (attese_documentali, catalogo_tributi, mappa_documenti)
-- ricevono la regola «lettura_ammessi», altrimenti le viste resterebbero vuote anche dopo l'accesso.
-- Nessuna funzione normale (non SECURITY DEFINER) legge o scrive queste tabelle (controllato su pg_proc): le funzioni del database non cambiano.
-- Nessuna parola di cancellazione o revoca.

alter view public.attese_mancanti set (security_invoker = true);
alter view public.cedolini_elenco set (security_invoker = true);
alter view public.f24_righe_uniche set (security_invoker = true);
alter view public.f24_unici set (security_invoker = true);
alter view public.mappa_documenti_drive set (security_invoker = true);
alter view public.partitario_stipendi_saldo set (security_invoker = true);
alter view public.ricette_ingredienti_costo set (security_invoker = true);
alter view public.sumup_coerenza_mesi set (security_invoker = true);
alter view public.sumup_versamenti_coerenza set (security_invoker = true);

do $mig$
declare t text;
begin
  foreach t in array array['assicurazioni_pagamenti','atti_riscossione','categoria_prima_20261116','compensazioni_controllo','f24_codice_atto','f24_copie',
                           'f24_ricevute_link','fatture_pdf_copie','iva_credito_catena','iva_liquidazioni_versamenti','preventivi_pagamenti','prima_nota_prove',
                           'regole_compensazione','attese_documentali','catalogo_tributi','mappa_documenti']
  loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $mig$;
