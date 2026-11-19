-- 0446: pagine «Collegamenti» e «Auto e conducenti» (19/11/2026).
-- Collegamenti: funzione di sola lettura (collegamenti_stato) sullo stato di Drive, posta, aggiornamenti dei conti e collegamenti tra documenti.
--   Mostra solo date, conteggi e nomi non riservati: mai token, chiavi o indirizzi di script (restano nella tabella impostazioni).
-- Auto e conducenti: i documenti letti NON dicono chi guidava (solo a chi è intestato il verbale). Tabella nuova
--   veicoli_conducenti dove il titolare scrive chi guidava, da quando a quando e la FONTE (obbligatoria). Nessun dato inventato.
-- Nessun drop, nessuna cancellazione: le assegnazioni si annullano con motivo.

-- Funzione (non vista): le tabelle impostazioni e posta_letti non hanno regola di lettura (contengono chiavi riservate),
-- quindi la lettura passa da qui, con il controllo dell'accesso, e restituisce solo date e conteggi.
create or replace function public.collegamenti_stato()
returns table (ordine int, area text, voce text, valore text, aggiornato timestamptz, stato text, nota text)
language sql stable security definer set search_path = '' as $f$
with i as (select chiave, valore as v from public.impostazioni),
g as (select
  (select v from i where chiave = 'drive_nuovi_dal') as drive_nuovi,
  (select v from i where chiave = 'drive_inventario_completato') as drive_inv,
  (select v from i where chiave = 'posta_ultimo_giro') as posta_giro,
  (select v from i where chiave = 'posta_fase') as posta_fase,
  (select v from i where chiave = 'posta_trovati') as posta_trovati,
  (select v from i where chiave = 'posta_rimasti') as posta_rimasti,
  (select v from i where chiave = 'posta_bloccati') as posta_bloccati,
  (select v from i where chiave = 'paypal_api_fino_al') as paypal,
  (select v from i where chiave = 'sumup_api_fino_al') as sumup)
select * from (
  select 1 as ordine, 'Drive'::text as area, 'File nell''inventario'::text as voce,
         (select count(*) from public.drive_inventario where not e_cartella)::text as valore,
         null::timestamptz as aggiornato, 'ok'::text as stato, 'File letti da Drive, cartelle escluse.'::text as nota
  union all select 2, 'Drive', 'Cartelle nell''inventario', (select count(*) from public.drive_inventario_cartelle)::text, null, 'ok', null
  union all select 3, 'Drive', 'File con errore di lettura', (select count(*) from public.drive_inventario where errore is not null)::text, null,
         case when (select count(*) from public.drive_inventario where errore is not null) = 0 then 'ok' else 'attenzione' end, 'Un file con errore non è stato letto: va guardato a mano.'
  union all select 4, 'Drive', 'Ultimo file nuovo visto in Drive', coalesce(to_char((g.drive_nuovi)::timestamptz at time zone 'Europe/Rome', 'DD/MM/YYYY HH24:MI'), 'mai'), (g.drive_nuovi)::timestamptz,
         case when g.drive_nuovi is null then 'fermo' when (g.drive_nuovi)::timestamptz > now() - interval '24 hours' then 'ok' else 'fermo' end, 'Il controllo gira ogni 10 minuti: senza file nuovi la data resta ferma, non è un errore.' from g
  union all select 5, 'Drive', 'Inventario completo fatto il', coalesce(to_char((g.drive_inv)::timestamptz at time zone 'Europe/Rome', 'DD/MM/YYYY HH24:MI'), 'mai'), (g.drive_inv)::timestamptz, 'ok', null from g
  union all select 6, 'Drive', 'Documenti con la posizione in Drive', (select count(distinct documento_id) from public.documenti_posizioni)::text, null, 'ok', 'Su ' || (select count(*) from public.documenti)::text || ' documenti nel database.'
  union all select 10, 'Posta', 'Messaggi letti', (select count(*) from public.posta_letti)::text, (select max(letto_il) from public.posta_letti), 'ok', 'Allegati letti: ' || coalesce((select sum(allegati) from public.posta_letti), 0)::text || '.'
  union all select 11, 'Posta', 'Ultima lettura', coalesce(to_char((g.posta_giro)::timestamptz at time zone 'Europe/Rome', 'DD/MM/YYYY HH24:MI'), 'mai'), (g.posta_giro)::timestamptz,
         case when g.posta_giro is null then 'fermo' when (g.posta_giro)::timestamptz > now() - interval '1 hour' then 'ok' else 'fermo' end, 'La posta si legge ogni 5 minuti.' from g
  union all select 12, 'Posta', 'Storico ancora da leggere', coalesce(g.posta_rimasti, 'non indicato'), null,
         case when coalesce(g.posta_rimasti, '0')::int > 0 then 'attenzione' else 'ok' end, 'Fase: ' || coalesce(g.posta_fase, 'non indicata') || '; messaggi trovati: ' || coalesce(g.posta_trovati, '?') || '.' from g
  union all select 13, 'Posta', 'Messaggi bloccati', coalesce(g.posta_bloccati, '0'), null, case when coalesce(g.posta_bloccati, '0')::int = 0 then 'ok' else 'attenzione' end, null from g
  union all select 20, 'Conti e incassi', 'PayPal: dati arrivati fino al', coalesce(to_char((g.paypal)::timestamptz at time zone 'Europe/Rome', 'DD/MM/YYYY HH24:MI'), 'mai'), (g.paypal)::timestamptz,
         case when g.paypal is null then 'fermo' when (g.paypal)::timestamptz > now() - interval '24 hours' then 'ok' else 'fermo' end, 'PayPal consegna i dati con qualche ora di ritardo.' from g
  union all select 21, 'Conti e incassi', 'SumUp: dati arrivati fino al', coalesce(g.sumup, 'mai'), null,
         case when g.sumup is null then 'fermo' when (g.sumup)::date >= current_date - 1 then 'ok' else 'fermo' end, 'Si aggiorna ogni ora.' from g
  union all select 30, 'Notifiche', 'Notifiche B&B non lette', (select count(*) from public.bb_notifiche where letta_il is null)::text, (select max(creato_il) from public.bb_notifiche), 'ok',
         'Totale notifiche B&B: ' || (select count(*) from public.bb_notifiche)::text || '. Non ci sono altri canali di notifica collegati (né Telegram né email dal gestionale).'
  union all select 40, 'Collegamenti tra documenti', 'Collegamenti registrati', (select count(*) from public.collegamenti)::text, (select max(creato_il) from public.collegamenti), 'ok',
         'Il dettaglio per tipo è nella pagina Controlli e consulente.'
) t where (select public.ammesso()) or auth.role() = 'service_role' order by ordine $f$;

-- AUTO E CONDUCENTI
create table if not exists public.veicoli_conducenti (
  id bigint generated always as identity primary key,
  targa text not null,
  conducente text not null,
  dal date not null,
  al date,
  fonte text not null,
  nota text,
  creato_da text,
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  constraint veicoli_conducenti_periodo check (al is null or al >= dal),
  constraint veicoli_conducenti_testi check (btrim(targa) <> '' and btrim(conducente) <> '' and btrim(fonte) <> ''),
  constraint veicoli_conducenti_annullo check ((annullato_il is null) = (annullato_motivo is null))
);
alter table public.veicoli_conducenti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'veicoli_conducenti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.veicoli_conducenti for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
create index if not exists veicoli_conducenti_targa_idx on public.veicoli_conducenti (targa) where annullato_il is null;

create or replace function public.conducente_assegna(p_targa text, p_conducente text, p_dal date, p_al date, p_fonte text, p_nota text default null)
returns bigint language plpgsql security definer set search_path = '' as $f$
declare nuovo bigint; t text := upper(btrim(coalesce(p_targa, '')));
begin
  if not ((select public.ammesso()) or auth.role() = 'service_role') then raise exception 'Accesso non ammesso'; end if;
  if t = '' or btrim(coalesce(p_conducente, '')) = '' then raise exception 'Servono targa e nome del conducente'; end if;
  if p_dal is null then raise exception 'Serve la data di inizio'; end if;
  if btrim(coalesce(p_fonte, '')) = '' then raise exception 'Scrivi la fonte: da dove sai chi guidava (documento, messaggio, parola del titolare)'; end if;
  if exists (select 1 from public.veicoli_conducenti c where c.targa = t and c.annullato_il is null
               and daterange(c.dal, coalesce(c.al, date '9999-12-31'), '[]') && daterange(p_dal, coalesce(p_al, date '9999-12-31'), '[]')) then
    raise exception 'Per questa targa c''è già un conducente in quel periodo: chiudi o annulla prima l''altro';
  end if;
  insert into public.veicoli_conducenti (targa, conducente, dal, al, fonte, nota, creato_da)
  values (t, btrim(p_conducente), p_dal, p_al, btrim(p_fonte), nullif(btrim(coalesce(p_nota, '')), ''), coalesce((select auth.jwt() ->> 'email'), 'sistema'))
  returning id into nuovo;
  return nuovo;
end $f$;

create or replace function public.conducente_chiudi(p_id bigint, p_al date)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not ((select public.ammesso()) or auth.role() = 'service_role') then raise exception 'Accesso non ammesso'; end if;
  update public.veicoli_conducenti set al = p_al where id = p_id and annullato_il is null and al is null and p_al >= dal;
  if not found then raise exception 'Assegnazione non trovata, già chiusa o data prima dell''inizio'; end if;
end $f$;

create or replace function public.conducente_annulla(p_id bigint, p_motivo text)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not ((select public.ammesso()) or auth.role() = 'service_role') then raise exception 'Accesso non ammesso'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'Scrivi il motivo'; end if;
  update public.veicoli_conducenti set annullato_il = now(), annullato_motivo = btrim(p_motivo) where id = p_id and annullato_il is null;
  if not found then raise exception 'Assegnazione non trovata o già annullata'; end if;
end $f$;

-- Per ogni targa dei verbali: quanti verbali, a chi sono intestati, chi guidava (se scritto) e quanti verbali restano senza conducente.
create or replace view public.veicoli_conducenti_elenco with (security_invoker = true) as
with t as (
  select targa from public.noleggi_veicoli_elenco
  union select targa from public.veicoli_conducenti where annullato_il is null
),
v as (select e.targa, e.numero, e.data_violazione from public.verbali_elenco e where e.targa is not null)
select t.targa,
       (n.verbali) as verbali, n.primo_verbale, n.ultimo_verbale, n.intestatari,
       coalesce(n.intestatario_persona, (vp.targa is not null)) as veicolo_personale,
       (select count(*) from public.veicoli_conducenti c where c.targa = t.targa and c.annullato_il is null) as assegnazioni,
       (select string_agg(c.conducente, ', ' order by c.dal desc) from public.veicoli_conducenti c where c.targa = t.targa and c.annullato_il is null and c.al is null) as conducente_attuale,
       (select count(*) from v where v.targa = t.targa
          and not exists (select 1 from public.veicoli_conducenti c where c.targa = t.targa and c.annullato_il is null
                            and v.data_violazione between c.dal and coalesce(c.al, date '9999-12-31'))) as verbali_senza_conducente
from t
left join public.noleggi_veicoli_elenco n on n.targa = t.targa
left join public.veicoli_personali vp on vp.targa = t.targa;

-- Per ogni verbale: il conducente indicato per quella data (se c'è).
create or replace view public.verbali_conducente with (security_invoker = true) as
select e.numero, e.targa, e.data_violazione, e.esito,
       (select string_agg(c.conducente, ', ') from public.veicoli_conducenti c
         where c.targa = e.targa and c.annullato_il is null and e.data_violazione between c.dal and coalesce(c.al, date '9999-12-31')) as conducente
from public.verbali_elenco e where e.targa is not null;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Auto e conducenti: chi guidava le auto? (19/11/2026)',
$t$Nei documenti letti c'è solo a chi è intestato il verbale (la società o una persona), non chi guidava: nessun verbale contiene il nome del conducente. Per questo la pagina «Auto e conducenti» parte vuota. Non ho inventato nessun nome.
Targhe con più verbali: GG782PN (13), GW980EP (12), GE911SC (10), DW730ZF (9, personale), GA304TA (8), GG262JA (5).
Domanda: per ogni targa, chi guidava e da quando a quando? Puoi scriverlo nella pagina (nome, periodo e fonte) oppure dirmelo qui. La fonte è obbligatoria: un documento, un messaggio o «parola del titolare».$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Auto e conducenti: chi guidava%');
