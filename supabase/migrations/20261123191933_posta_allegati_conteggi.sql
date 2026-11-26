-- 0671 (tappa 2, 23/11/2026): la pagina «Posta da leggere» non scarica più i 9.651 allegati per contarli: i conteggi per giudizio li dà questa vista (security_invoker: valgono le regole di accesso della tabella).
create or replace view public.posta_allegati_conteggi with (security_invoker = true) as
select giudizio, count(*)::integer as n from public.posta_allegati group by giudizio;
