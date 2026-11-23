-- 0647: F24 senza doppi (titolare 23/11/2026: «parti dagli F24 doppi»).
-- Problema: la pagina F24 e il Pacchetto commercialista leggevano f24_elenco, che mostrava anche le 191 copie già riconosciute (f24_copie):
-- 973 F24 invece di 782, saldi gonfiati. Inoltre 40 F24 erano copie non ancora riconosciute (stessa data, stesso saldo, stesse righe, protocollo uguale
-- oppure protocollo ricostruito «SPORTELLO …» accanto a uno vero).
-- 1) funzione f24_segna_copie(): riconosce le copie con la regola sotto e le scrive in f24_copie (idempotente, non cancella nulla);
-- 2) f24_elenco non mostra più le copie e ha n_copie come ultima colonna (le copie restano in f24_copie e i loro originali su Drive);
-- 3) lavoro pianificato giornaliero (si ferma con cron.alter_job).
-- Regola: in un gruppo con stessa data, stesso saldo (>0) e stesse righe (codice, mese, anno, debito, credito) tra gli F24 non personali e non già copie:
--  - se i protocolli «veri» (non SPORTELLO) sono al più uno, l'F24 principale è: quello già usato da altre tabelle (rate, crediti, IVA, ricevute),
--    altrimenti quello con protocollo vero, altrimenti il più vecchio; gli altri diventano copie;
--  - se due F24 del gruppo sono già usati da altre tabelle, o ci sono più protocolli veri diversi, il gruppo NON si tocca (resta da guardare).
-- Affidabilità: «alta» se c'è un protocollo vero (stessa operazione), «media» se sono tutti protocolli ricostruiti.
create or replace function public.f24_segna_copie() returns integer
language plpgsql security definer set search_path = public as $fn$
declare v_n integer;
begin
  with refs as (
    select f24_id id from public.riscossione_rate where f24_id is not null
    union select f24_id from public.inps_dilazioni_rate where f24_id is not null
    union select f24_id from public.crediti_f24_fonti where f24_id is not null
    union select f24_id from public.iva_liquidazioni_versamenti where f24_id is not null
    union select f24_id from public.f24_ricevute_link where f24_id is not null
    union select f24_principale_id from public.f24_ricevute_link where f24_principale_id is not null
    union select f24_id from public.f24_prova_cassetto),
  sig as (
    select u.id, u.data_versamento d, u.saldo s, u.protocollo, u.creato_il, (u.protocollo like 'SPORTELLO%') ric, (u.id in (select id from refs)) rif,
      (select string_agg(r.codice || ':' || coalesce(r.mese::text, '') || ':' || coalesce(r.anno::text, '') || ':' || r.debito || ':' || r.credito, '|' order by r.codice, r.mese, r.anno, r.debito, r.credito)
         from public.f24_righe r where r.f24_id = u.id) rs
    from public.f24_unici u where u.saldo > 0),
  ok as (
    select d, s, rs from sig group by 1, 2, 3
    having count(*) > 1 and count(distinct protocollo) filter (where not ric) <= 1 and count(*) filter (where rif) <= 1),
  ord as (
    select sig.*, row_number() over (partition by sig.d, sig.s, sig.rs order by sig.rif desc, sig.ric asc, sig.creato_il, sig.id) rn,
           first_value(sig.id) over (partition by sig.d, sig.s, sig.rs order by sig.rif desc, sig.ric asc, sig.creato_il, sig.id) principale,
           bool_and(sig.ric) over (partition by sig.d, sig.s, sig.rs) tutti_ric
    from sig join ok using (d, s, rs)),
  ins as (
    insert into public.f24_copie (f24_id, principale_id, motivo, affidabilita)
    select id, principale, 'copia della stessa operazione: stessa data, stesso saldo e stesse righe (' ||
             case when tutti_ric then 'tutti protocolli ricostruiti' when ric then 'protocollo ricostruito accanto a quello vero' else 'stesso protocollo' end || ') - 23/11/2026',
           case when tutti_ric then 'media' else 'alta' end
    from ord where rn > 1
    on conflict (f24_id) do nothing returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $fn$;
revoke all on function public.f24_segna_copie() from public, anon, authenticated;

select public.f24_segna_copie();

do $$
declare d text;
begin
  d := pg_get_viewdef('public.f24_elenco'::regclass);
  if d !~ 'n_copie' then
    d := regexp_replace(d, ';\s*$', '');
    d := replace(d, 'WHERE (NOT f.personale)', 'WHERE ((NOT f.personale) AND (NOT (EXISTS ( SELECT 1 FROM f24_copie c WHERE (c.f24_id = f.id)))))');
    d := replace(d, E'AS drive_id\n', E'AS drive_id,\n    ( SELECT count(*) FROM f24_copie c WHERE (c.principale_id = f.id)) AS n_copie\n');
    if d !~ 'n_copie' or d !~ 'f24_copie c WHERE \(c\.f24_id' then raise exception 'f24_elenco non modificata'; end if;
    execute 'create or replace view public.f24_elenco with (security_invoker = true) as ' || d;
  end if;
end $$;

select cron.schedule('f24-segna-copie', '23 5 * * *', $$select public.f24_segna_copie()$$);
