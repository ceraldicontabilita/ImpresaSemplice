-- 0583: ferie e permessi dai cedolini + permessi mensili obbligatori nel foglio presenze (risposte del titolare, 21/11/2026).
-- Regola del titolare: ferie e ROL/permessi si leggono SOLO dal cedolino (riquadro «Ratei»: Residuo AP, Maturato, Goduto, Saldo; ferie in giorni, permessi in ore).
-- Dal mese prossimo il conteggio continua: saldo dell'ultimo cedolino meno le ferie del foglio presenze e i permessi confermati dopo quel cedolino; il cedolino successivo riparte da zero (è la fonte).
-- Ogni mese il sistema propone per ogni dipendente 6 ore a settimana di permesso (modificabile per persona); il foglio presenze non si segna inviato se mancano i permessi confermati (dal 11/2026).

create table if not exists public.cedolini_ratei (
  cedolino_id uuid not null references public.cedolini(id),
  voce text not null check (voce in ('ferie', 'permessi')),
  unita text not null,
  residuo_ap numeric, maturato numeric, goduto numeric,
  saldo numeric not null,
  dettaglio_certo boolean not null default true,
  letto_il timestamptz not null default now(),
  primary key (cedolino_id, voce)
);
create table if not exists public.permessi_regole (
  dipendente_id uuid primary key references public.dipendenti(id),
  ore_settimana numeric not null default 6 check (ore_settimana >= 0 and ore_settimana <= 40),
  aggiornato_il timestamptz not null default now()
);
create table if not exists public.permessi_mensili (
  dipendente_id uuid not null references public.dipendenti(id),
  mese date not null check (mese = date_trunc('month', mese)::date),
  ore_proposte numeric not null,
  ore_confermate numeric check (ore_confermate is null or ore_confermate >= 0),
  confermato_il timestamptz,
  primary key (dipendente_id, mese)
);
alter table public.cedolini_ratei enable row level security;
alter table public.permessi_regole enable row level security;
alter table public.permessi_mensili enable row level security;
do $$ declare t text; begin
  foreach t in array array['cedolini_ratei', 'permessi_regole', 'permessi_mensili'] loop
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    end if;
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Assegna i numeri stampati nel riquadro alle colonne Residuo AP / Maturato / Goduto / Saldo. Le colonne a zero non sono stampate:
-- si prova ogni assegnazione possibile e vale solo quella con residuo + maturato − goduto = saldo. Il saldo (ultimo numero) è sempre quello che conta.
create or replace function public.ratei_colonne(p_numeri text) returns jsonb language plpgsql immutable as $$
declare v numeric[]; n int;
begin
  select array_agg(replace(x, ',', '.')::numeric order by o) into v from regexp_split_to_table(btrim(p_numeri), '\s+') with ordinality as t(x, o);
  n := coalesce(array_length(v, 1), 0);
  if n = 4 then
    if abs(v[1] + v[2] - v[3] - v[4]) < 0.01 then return jsonb_build_object('residuo', v[1], 'maturato', v[2], 'goduto', v[3], 'saldo', v[4], 'certo', true); end if;
  elsif n = 3 then
    if abs(v[1] - v[2] - v[3]) < 0.01 then return jsonb_build_object('residuo', 0, 'maturato', v[1], 'goduto', v[2], 'saldo', v[3], 'certo', false);
    elsif abs(v[1] + v[2] - v[3]) < 0.01 then return jsonb_build_object('residuo', v[1], 'maturato', v[2], 'goduto', 0, 'saldo', v[3], 'certo', false); end if;
  elsif n = 2 then
    if abs(v[1] - v[2]) < 0.01 then return jsonb_build_object('goduto', 0, 'saldo', v[2], 'certo', false); end if;
  elsif n = 1 then
    return jsonb_build_object('saldo', v[1], 'certo', false);
  end if;
  return null;
end $$;

-- Lettore: dal CONTENUTO dei cedolini (documenti_testo) legge il riquadro Ratei. Idempotente; si lancia a mano o dal lavoro pianificato.
create or replace function public.cedolini_ratei_leggi() returns integer language plpgsql security definer set search_path to '' as $$
declare r record; m text[]; j jsonb; n int := 0;
begin
  if coalesce(auth.role(), '') = 'anon' or (coalesce(auth.role(), '') = 'authenticated' and not public.ammesso()) then raise exception 'non autorizzato'; end if;
  for r in select c.id, t.testo from public.cedolini c join public.documenti_testo t on t.documento_id = c.documento_id
           where t.testo like '%Residuo AP%' and not exists (select 1 from public.cedolini_ratei q where q.cedolino_id = c.id) loop
    m := regexp_match(r.testo, '\n((?:-?[0-9]+,[0-9]{5}[ ]+){1,4})GG\.[ ]*\n[ ]*Ferie');
    if m is not null then
      j := public.ratei_colonne(m[1]);
      if j is not null then
        insert into public.cedolini_ratei (cedolino_id, voce, unita, residuo_ap, maturato, goduto, saldo, dettaglio_certo)
        values (r.id, 'ferie', 'giorni', (j->>'residuo')::numeric, (j->>'maturato')::numeric, (j->>'goduto')::numeric, (j->>'saldo')::numeric, (j->>'certo')::boolean) on conflict do nothing;
        n := n + 1;
      end if;
    end if;
    m := regexp_match(r.testo, 'Permessi[ ]+((?:-?[0-9]+,[0-9]{5}[ ]+){1,4})ORE');
    if m is not null then
      j := public.ratei_colonne(m[1]);
      if j is not null then
        insert into public.cedolini_ratei (cedolino_id, voce, unita, residuo_ap, maturato, goduto, saldo, dettaglio_certo)
        values (r.id, 'permessi', 'ore', (j->>'residuo')::numeric, (j->>'maturato')::numeric, (j->>'goduto')::numeric, (j->>'saldo')::numeric, (j->>'certo')::boolean) on conflict do nothing;
        n := n + 1;
      end if;
    end if;
  end loop;
  return n;
end $$;
select cron.schedule('cedolini-ratei', '7-59/30 * * * *', $$select public.cedolini_ratei_leggi()$$);

-- Saldi: ultimo cedolino di ogni dipendente attivo (se non ha il riquadro ratei, come i soci, ferie e permessi restano vuoti); dopo quel mese si scalano le ferie del foglio presenze e i permessi confermati.
create or replace view public.ferie_permessi_saldi with (security_invoker = true) as
select d.id as dipendente_id, d.nominativo, u.anno, u.mese,
       u.ferie_saldo as ferie_saldo_gg, u.permessi_saldo as permessi_saldo_ore,
       coalesce((select count(*) from public.presenze x where x.dipendente_id = d.id and x.voce = 'ferie'
                  and x.data > (make_date(u.anno, u.mese, 1) + interval '1 month - 1 day')::date), 0) as ferie_godute_dopo,
       coalesce((select sum(pm.ore_confermate) from public.permessi_mensili pm where pm.dipendente_id = d.id and pm.mese > make_date(u.anno, u.mese, 1)), 0) as permessi_confermati_dopo
from public.dipendenti d
left join lateral (
  select c.anno, c.mese,
         (select q.saldo from public.cedolini_ratei q where q.cedolino_id = c.id and q.voce = 'ferie') as ferie_saldo,
         (select q.saldo from public.cedolini_ratei q where q.cedolino_id = c.id and q.voce = 'permessi') as permessi_saldo
  from public.cedolini c
  where (c.codice_fiscale = d.codice_fiscale or upper(c.nominativo) = upper(d.nominativo))
  order by c.anno desc, c.mese desc limit 1) u on true
where d.attivo;
alter view public.ferie_permessi_saldi set (security_invoker = true);
grant select on public.ferie_permessi_saldi to authenticated;

create or replace view public.permessi_mensili_elenco with (security_invoker = true) as
select pm.mese, pm.dipendente_id, d.nominativo, coalesce(r.ore_settimana, 6) as ore_settimana, pm.ore_proposte, pm.ore_confermate, pm.confermato_il
from public.permessi_mensili pm join public.dipendenti d on d.id = pm.dipendente_id left join public.permessi_regole r on r.dipendente_id = pm.dipendente_id;
alter view public.permessi_mensili_elenco set (security_invoker = true);
grant select on public.permessi_mensili_elenco to authenticated;

-- Proposta del mese: ore a settimana (6 se non scelte) per le settimane del mese (giorni/7), arrotondate alla mezz'ora. Non tocca le righe già presenti.
create or replace function public.permessi_proponi(p_mese date) returns integer language plpgsql security definer set search_path to '' as $$
declare v_m date := date_trunc('month', p_mese)::date; n int;
begin
  if coalesce(auth.role(), '') = 'anon' or (coalesce(auth.role(), '') = 'authenticated' and not public.ammesso()) then raise exception 'non autorizzato'; end if;
  insert into public.permessi_mensili (dipendente_id, mese, ore_proposte)
  select d.id, v_m, round(coalesce(r.ore_settimana, 6) * (extract(day from (v_m + interval '1 month - 1 day'))::numeric / 7) * 2) / 2
  from public.dipendenti d left join public.permessi_regole r on r.dipendente_id = d.id
  where d.attivo
  on conflict (dipendente_id, mese) do nothing;
  get diagnostics n = row_count;
  return n;
end $$;
create or replace function public.permessi_imposta(p_dipendente uuid, p_mese date, p_ore numeric) returns text language plpgsql security definer set search_path to '' as $$
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_ore is null or p_ore < 0 then raise exception 'ore non valide'; end if;
  update public.permessi_mensili set ore_confermate = p_ore, confermato_il = now()
   where dipendente_id = p_dipendente and mese = date_trunc('month', p_mese)::date;
  if not found then return 'non_trovato'; end if;
  return 'ok';
end $$;
create or replace function public.permessi_conferma_mese(p_mese date) returns integer language plpgsql security definer set search_path to '' as $$
declare n int;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  update public.permessi_mensili set ore_confermate = ore_proposte, confermato_il = now()
   where mese = date_trunc('month', p_mese)::date and ore_confermate is null;
  get diagnostics n = row_count;
  return n;
end $$;
create or replace function public.permessi_regola_imposta(p_dipendente uuid, p_ore_settimana numeric) returns text language plpgsql security definer set search_path to '' as $$
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_ore_settimana is null or p_ore_settimana < 0 or p_ore_settimana > 40 then raise exception 'ore non valide'; end if;
  insert into public.permessi_regole (dipendente_id, ore_settimana) values (p_dipendente, p_ore_settimana)
  on conflict (dipendente_id) do update set ore_settimana = excluded.ore_settimana, aggiornato_il = now();
  -- le proposte non ancora confermate dei mesi futuri e del mese in corso si ricalcolano
  update public.permessi_mensili pm set ore_proposte = round(p_ore_settimana * (extract(day from (pm.mese + interval '1 month - 1 day'))::numeric / 7) * 2) / 2
   where pm.dipendente_id = p_dipendente and pm.ore_confermate is null;
  return 'ok';
end $$;
grant execute on function public.permessi_proponi(date), public.permessi_imposta(uuid, date, numeric), public.permessi_conferma_mese(date), public.permessi_regola_imposta(uuid, numeric) to authenticated;

-- Il foglio presenze non si segna inviato se mancano i permessi confermati (dal mese 11/2026).
create or replace function public.presenze_invio_registra(p_mese date, p_canale text default null, p_nota text default null) returns bigint
 language plpgsql security definer set search_path to '' as $function$
declare v_id bigint; v_m date := date_trunc('month', p_mese)::date; v_mancano text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_m >= date '2026-11-01' then
    perform public.permessi_proponi(v_m);
    select string_agg(d.nominativo, ', ' order by d.nominativo) into v_mancano
      from public.permessi_mensili pm join public.dipendenti d on d.id = pm.dipendente_id
     where pm.mese = v_m and pm.ore_confermate is null;
    if v_mancano is not null then raise exception 'Il foglio non si chiude: mancano i permessi di %', v_mancano; end if;
  end if;
  insert into public.presenze_invii (mese, canale, nota) values (v_m, nullif(btrim(p_canale), ''), nullif(btrim(p_nota), '')) returning id into v_id;
  return v_id;
end $function$;

-- Decisioni del titolare sulle domande 107-111: ferie/ROL solo dal cedolino (fatto qui); niente responsabile turni; pacchetto mensile per il commercialista: sì (da costruire).
-- Restano aperte: libro giornale (spiegato il beneficio, attende la scelta) e QR ospite/asporto (prezzo del menu confermato; termine delle 14:00 da spiegare).
update public.promemoria_titolare set stato = 'chiuso'
 where argomento in ('Vecchio gestionale: ferie e ROL', 'Vecchio gestionale: responsabile turni', 'Vecchio gestionale: pacchetto mensile per il commercialista') and stato <> 'chiuso';
update public.promemoria_titolare set dettaglio = 'Risposta del titolare (21/11/2026): il prezzo banco è già nel menu, quindi il QR ospite addebita l''importo del menu (come nel nuovo). Resta da decidere solo il termine dell''asporto («entro le 14:00 del giorno prima», come nel vecchio): spiegato in chat, attende la risposta.'
 where argomento = 'B&B: QR ospite, quanto si addebita e termine asporto';
