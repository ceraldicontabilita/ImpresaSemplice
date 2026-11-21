-- 0594: sei sorgenti di lettura che l'utente ammesso non riusciva a leggere (controllo pagine 21/11/2026).
-- Le viste originali leggevano tabelle senza permesso per «authenticated» (dipendenti, magazzino_pin_errori,
-- utenti_ammessi, impostazioni). Si tiene la vista originale in uno schema chiuso («privato», nessun accesso
-- a anon e authenticated) e la si espone con una vista «definer» che risponde solo se public.ammesso().
-- Applicata a mano nel database il 21/11/2026; qui è salvata la stessa sequenza.

create schema if not exists privato;

-- 1) le quattro viste che leggono tabelle riservate
alter view public.accessi_pin_errori_giorno rename to accessi_pin_errori_giorno_interna;
alter view public.permessi_mensili_elenco rename to permessi_mensili_elenco_interna;
alter view public.ferie_permessi_saldi rename to ferie_permessi_saldi_interna;
alter view public.bonifici_dipendenti_da_associare rename to bonifici_dipendenti_da_associare_interna;

alter view public.accessi_pin_errori_giorno_interna set (security_invoker = false);
alter view public.permessi_mensili_elenco_interna set (security_invoker = false);
alter view public.ferie_permessi_saldi_interna set (security_invoker = false);
alter view public.bonifici_dipendenti_da_associare_interna set (security_invoker = false);

alter view public.accessi_pin_errori_giorno_interna set schema privato;
alter view public.permessi_mensili_elenco_interna set schema privato;
alter view public.ferie_permessi_saldi_interna set schema privato;
alter view public.bonifici_dipendenti_da_associare_interna set schema privato;

create view public.accessi_pin_errori_giorno with (security_invoker = false) as
  select * from privato.accessi_pin_errori_giorno_interna where public.ammesso();
create view public.permessi_mensili_elenco with (security_invoker = false) as
  select * from privato.permessi_mensili_elenco_interna where public.ammesso();
create view public.ferie_permessi_saldi with (security_invoker = false) as
  select * from privato.ferie_permessi_saldi_interna where public.ammesso();
create view public.bonifici_dipendenti_da_associare with (security_invoker = false) as
  select * from privato.bonifici_dipendenti_da_associare_interna where public.ammesso();

-- 2) elenco utenti ammessi e impostazioni «bb_» / «posta_» (senza i segreti)
create view public.utenti_ammessi_elenco with (security_invoker = false) as
  select email, aggiunto_il from public.utenti_ammessi where public.ammesso();
create view public.impostazioni_leggibili with (security_invoker = false) as
  select chiave, valore from public.impostazioni
  where (chiave like 'bb\_%' or chiave like 'posta\_%') and public.ammesso();

grant select on public.accessi_pin_errori_giorno, public.permessi_mensili_elenco, public.ferie_permessi_saldi,
  public.bonifici_dipendenti_da_associare, public.utenti_ammessi_elenco, public.impostazioni_leggibili to authenticated;
