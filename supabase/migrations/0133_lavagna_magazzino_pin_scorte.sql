-- Lavagna del magazzino, prelievo con PIN personale a scadenza breve, scorte minime con carrello automatico (richieste del titolare, 13/11/2026).
--  • Lavagna: promemoria dei prodotti da prendere dal magazzino, visibile sul tablet del magazzino. Un operatore legge la voce e la prende con il PIN personale dell'anagrafica dipendente;
--    il PIN apre una sessione di 3 minuti (poi scade). Il prelievo scarica dal magazzino con il FIFO e registra chi l'ha preso.
--  • Scorte minime: quando un prodotto (nome nostro) scende sotto la soglia, nel carrello dell'ordine entra da solo l'articolo preimpostato con la quantità preimpostata;
--    l'amministratore conferma o modifica e invia l'ordine (diviso per fornitore).
--  • Il PIN non si conserva in chiaro; si genera dall'anagrafica dipendente e si mostra una sola volta; PIN diversi per ogni dipendente attivo; troppi errori = blocco di 15 minuti.
create table if not exists public.dipendenti (
  id uuid primary key default gen_random_uuid(), nominativo text not null, codice_fiscale text unique, attivo boolean not null default true, pin_hash text, pin_impostato_il timestamptz,
  origine text not null default 'cedolini', creato_il timestamptz not null default now()
);
alter table public.dipendenti enable row level security;
revoke all on public.dipendenti from anon, authenticated;
insert into public.dipendenti (nominativo, codice_fiscale, attivo)
select distinct on (c.codice_fiscale) c.nominativo, c.codice_fiscale,
       (c.anno * 12 + c.mese) >= (extract(year from current_date)::int * 12 + extract(month from current_date)::int) - 4
from public.cedolini c where c.codice_fiscale is not null and c.nominativo is not null order by c.codice_fiscale, c.anno desc, c.mese desc
on conflict (codice_fiscale) do nothing;

create or replace view public.dipendenti_elenco as
select d.id, d.nominativo, d.codice_fiscale, d.attivo, (d.pin_hash is not null) as pin_impostato, d.pin_impostato_il
from public.dipendenti d where public.ammesso();
revoke all on public.dipendenti_elenco from anon;
grant select on public.dipendenti_elenco to authenticated;

create table if not exists public.magazzino_sessioni (token text primary key, dipendente_id uuid not null references public.dipendenti (id), creato_il timestamptz not null default now(), scade_il timestamptz not null);
create table if not exists public.magazzino_pin_errori (id bigserial primary key, il timestamptz not null default now());
alter table public.magazzino_sessioni enable row level security; alter table public.magazzino_pin_errori enable row level security;
revoke all on public.magazzino_sessioni, public.magazzino_pin_errori from anon, authenticated;

create or replace function public.dipendente_pin_genera(p_id uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare v_pin text; i integer := 0;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if not exists (select 1 from public.dipendenti where id = p_id) then raise exception 'dipendente inesistente'; end if;
  loop
    v_pin := lpad((floor(random() * 1000000))::int::text, 6, '0');
    exit when not exists (select 1 from public.dipendenti where attivo and pin_hash is not null and id <> p_id and extensions.crypt(v_pin, pin_hash) = pin_hash);
    i := i + 1; if i > 50 then raise exception 'non riesco a generare un PIN libero'; end if;
  end loop;
  update public.dipendenti set pin_hash = extensions.crypt(v_pin, extensions.gen_salt('bf')), pin_impostato_il = now() where id = p_id;
  return v_pin;
end $$;
create or replace function public.dipendente_salva(p_id uuid, p_attivo boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.dipendenti set attivo = p_attivo where id = p_id;
end $$;
revoke all on function public.dipendente_pin_genera(uuid), public.dipendente_salva(uuid, boolean) from public, anon;
grant execute on function public.dipendente_pin_genera(uuid), public.dipendente_salva(uuid, boolean) to authenticated;

create or replace function public.magazzino_pin_sessione(p_pin text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare d record; v_token text;
begin
  delete from public.magazzino_sessioni where scade_il < now() - interval '1 day';
  delete from public.magazzino_pin_errori where il < now() - interval '1 day';
  if (select count(*) from public.magazzino_pin_errori where il > now() - interval '15 minutes') >= 10 then return jsonb_build_object('esito', 'bloccato'); end if;
  if p_pin !~ '^\d{6}$' then insert into public.magazzino_pin_errori default values; return jsonb_build_object('esito', 'pin_errato'); end if;
  select id, nominativo into d from public.dipendenti where attivo and pin_hash is not null and extensions.crypt(p_pin, pin_hash) = pin_hash limit 1;
  if not found then insert into public.magazzino_pin_errori default values; return jsonb_build_object('esito', 'pin_errato'); end if;
  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.magazzino_sessioni (token, dipendente_id, scade_il) values (v_token, d.id, now() + interval '3 minutes');
  return jsonb_build_object('esito', 'ok', 'token', v_token, 'nome', d.nominativo, 'scade_il', now() + interval '3 minutes');
end $$;
create or replace function public.magazzino_sessione(p_token text) returns public.dipendenti
language plpgsql security definer set search_path = '' as $$
declare d public.dipendenti;
begin
  select dp.* into d from public.magazzino_sessioni s join public.dipendenti dp on dp.id = s.dipendente_id where s.token = p_token and s.scade_il > now() and dp.attivo;
  if not found then raise exception 'sessione scaduta: rimetti il PIN'; end if;
  return d;
end $$;
revoke all on function public.magazzino_pin_sessione(text), public.magazzino_sessione(text) from public, anon, authenticated;

create table if not exists public.lavagna_magazzino (
  id bigserial primary key, nome_nostro_id uuid references public.nomi_nostri (id), testo text not null check (btrim(testo) <> ''), quantita numeric not null check (quantita > 0), unita text not null check (unita in ('g','kg','ml','l','pz')),
  stato text not null default 'da_prendere' check (stato in ('da_prendere','preso','annullata')), nota text, creato_da text, creato_il timestamptz not null default now(), preso_da text, preso_da_id uuid references public.dipendenti (id), preso_il timestamptz
);
alter table public.lavagna_magazzino enable row level security;
create policy lettura_ammessi on public.lavagna_magazzino for select to authenticated using (public.ammesso());
revoke all on public.lavagna_magazzino from anon; grant select on public.lavagna_magazzino to authenticated;

create or replace function public.lavagna_aggiungi(p_nome uuid, p_testo text, p_quantita numeric, p_unita text) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_id bigint; v_t text := btrim(coalesce(p_testo, ''));
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_nome is not null and v_t = '' then select nome into v_t from public.nomi_nostri where id = p_nome; end if;
  insert into public.lavagna_magazzino (nome_nostro_id, testo, quantita, unita, creato_da) values (p_nome, v_t, p_quantita, p_unita, auth.jwt()->>'email') returning id into v_id;
  return v_id;
end $$;
create or replace function public.lavagna_annulla(p_id bigint) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.lavagna_magazzino set stato = 'annullata' where id = p_id and stato = 'da_prendere';
end $$;
revoke all on function public.lavagna_aggiungi(uuid, text, numeric, text), public.lavagna_annulla(bigint) from public, anon;
grant execute on function public.lavagna_aggiungi(uuid, text, numeric, text), public.lavagna_annulla(bigint) to authenticated;

create or replace function public.lavagna_elenco_tablet() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'testo', testo, 'quantita', quantita, 'unita', unita, 'nota', nota) order by creato_il), '[]'::jsonb)
  from public.lavagna_magazzino where stato = 'da_prendere'
$$;
revoke all on function public.lavagna_elenco_tablet() from public, anon, authenticated;

-- Scarico FIFO in unità base per chi non è un utente dell'applicazione (operatore del tablet): stessa logica di magazzino_scarica_base, firma dell'operatore al posto dell'accesso.
create or replace function public.magazzino_scarica_interna(p_nome uuid, p_base numeric, p_famiglia text, p_origine text, p_chiave uuid, p_operatore text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_nome text; v_limite date; v_oggi date := (now() at time zone 'Europe/Rome')::date; v_disp numeric; v_resto numeric := p_base; l record; f numeric; v_prendo numeric;
begin
  if p_base is null or p_base <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  if exists (select 1 from public.magazzino_movimenti where chiave = p_chiave and tipo = 'scarico') then return jsonb_build_object('esito', 'gia_scaricato'); end if;
  select nome into v_nome from public.nomi_nostri where id = p_nome;
  if v_nome is null then raise exception 'nome nostro inesistente'; end if;
  perform pg_advisory_xact_lock(hashtext('magazzino_' || p_nome::text));
  v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
  select coalesce(sum(x.giacenza * (x.fatt->>'base')::numeric), 0) into v_disp from (
    select giacenza, public.lotto_base(descrizione, unita, p_famiglia) as fatt from public.magazzino_lotti where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite) x where x.fatt->>'famiglia' = p_famiglia;
  if v_disp < p_base then return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_disp, 'richiesta', p_base); end if;
  for l in select riga_id, giacenza, unita, public.lotto_base(descrizione, unita, p_famiglia) as fatt from public.magazzino_lotti
            where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite order by data_fattura, riga_id loop
    exit when v_resto < 0.5;
    if l.fatt is null or l.fatt->>'famiglia' <> p_famiglia then continue; end if;
    f := (l.fatt->>'base')::numeric;
    v_prendo := least(l.giacenza, greatest(0.001, round(v_resto / f, 3)));
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore) values (l.riga_id, 'scarico', v_prendo, l.unita, 'fifo', btrim(p_origine), p_chiave, p_operatore);
    v_resto := v_resto - v_prendo * f;
  end loop;
  return jsonb_build_object('esito', 'scaricato');
end $$;
revoke all on function public.magazzino_scarica_interna(uuid, numeric, text, text, uuid, text) from public, anon, authenticated;

create or replace function public.lavagna_prendi(p_token text, p_voce bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare d public.dipendenti; v public.lavagna_magazzino; fam text; base numeric; r jsonb; v_nota text := null;
begin
  d := public.magazzino_sessione(p_token);
  select * into v from public.lavagna_magazzino where id = p_voce for update;
  if not found or v.stato <> 'da_prendere' then return jsonb_build_object('esito', 'non_disponibile'); end if;
  if v.nome_nostro_id is not null then
    fam := public.unita_famiglia(v.unita); base := v.quantita * public.unita_fattore(v.unita);
    r := public.magazzino_scarica_interna(v.nome_nostro_id, base, fam, 'Prelievo dalla lavagna', md5('lavagna/' || v.id::text)::uuid, d.nominativo);
    if r->>'esito' not in ('scaricato','gia_scaricato') then v_nota := 'scarico non registrato: giacenza insufficiente in magazzino'; end if;
  else v_nota := 'voce libera: nessuno scarico'; end if;
  update public.lavagna_magazzino set stato = 'preso', preso_da = d.nominativo, preso_da_id = d.id, preso_il = now(), nota = coalesce(v_nota, nota) where id = p_voce;
  return jsonb_build_object('esito', 'preso', 'nota', v_nota, 'nome', d.nominativo);
end $$;
revoke all on function public.lavagna_prendi(text, bigint) from public, anon, authenticated;

-- Scorte minime e carrello automatico
alter table public.ordini_carrello add column if not exists automatica boolean not null default false, add column if not exists da_scorta uuid;
create table if not exists public.scorte_minime (
  nome_nostro_id uuid primary key references public.nomi_nostri (id), famiglia text not null check (famiglia in ('massa','volume','pezzi')), minima numeric not null check (minima >= 0),
  ordine_quantita numeric not null check (ordine_quantita > 0), ordine_unita text, soggetto_id uuid references public.soggetti (id), articolo_chiave text, attiva boolean not null default true, aggiornata_il timestamptz not null default now()
);
alter table public.scorte_minime enable row level security;
create policy lettura_ammessi on public.scorte_minime for select to authenticated using (public.ammesso());
revoke all on public.scorte_minime from anon; grant select on public.scorte_minime to authenticated;
create or replace function public.scorta_salva(p_nome uuid, p_famiglia text, p_minima numeric, p_quantita numeric, p_unita text, p_soggetto uuid, p_chiave text, p_attiva boolean default true) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  insert into public.scorte_minime (nome_nostro_id, famiglia, minima, ordine_quantita, ordine_unita, soggetto_id, articolo_chiave, attiva) values (p_nome, p_famiglia, p_minima, p_quantita, nullif(p_unita, ''), p_soggetto, p_chiave, p_attiva)
  on conflict (nome_nostro_id) do update set famiglia = excluded.famiglia, minima = excluded.minima, ordine_quantita = excluded.ordine_quantita, ordine_unita = excluded.ordine_unita, soggetto_id = excluded.soggetto_id, articolo_chiave = excluded.articolo_chiave, attiva = excluded.attiva, aggiornata_il = now();
  perform public.scorta_controlla(p_nome);
end $$;
revoke all on function public.scorta_salva(uuid, text, numeric, numeric, text, uuid, text, boolean) from public, anon;
grant execute on function public.scorta_salva(uuid, text, numeric, numeric, text, uuid, text, boolean) to authenticated;

create or replace function public.scorta_controlla(p_nome uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.scorte_minime; giac numeric;
begin
  select * into s from public.scorte_minime where nome_nostro_id = p_nome and attiva;
  if not found or s.soggetto_id is null or s.articolo_chiave is null then return; end if;
  select coalesce(sum(l.giacenza * (public.lotto_base(l.descrizione, l.unita, s.famiglia)->>'base')::numeric), 0) into giac from public.magazzino_lotti l
   where l.nome_nostro_id = p_nome and l.giacenza > 0 and public.lotto_base(l.descrizione, l.unita, s.famiglia) is not null;
  if giac >= s.minima then return; end if;
  if exists (select 1 from public.ordini_carrello where ordine_id is null and rimossa_il is null and (da_scorta = p_nome or (soggetto_id = s.soggetto_id and articolo_chiave = s.articolo_chiave))) then return; end if;
  insert into public.ordini_carrello (soggetto_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota, aggiunto_da, automatica, da_scorta)
  select s.soggetto_id, s.articolo_chiave, p.descrizione, s.ordine_quantita, coalesce(s.ordine_unita, p.unita), p.prezzo_unitario, 'Sotto scorta minima', 'sistema', true, p_nome
  from public.ordini_prezzi_ultimi p where p.soggetto_id = s.soggetto_id and p.chiave = s.articolo_chiave;
end $$;
revoke all on function public.scorta_controlla(uuid) from public, anon, authenticated;

create or replace function public.trg_scorta_dopo_scarico() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_nome uuid;
begin
  select af.nome_nostro_id into v_nome from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id
    join public.articoli_fornitore af on af.soggetto_id = f.soggetto_id and af.chiave = public.lotti_chiave(fr.descrizione) where fr.id = new.riga_id;
  if v_nome is not null then perform public.scorta_controlla(v_nome); end if;
  return new;
end $$;
revoke all on function public.trg_scorta_dopo_scarico() from public, anon, authenticated;
drop trigger if exists magazzino_scorta_minima on public.magazzino_movimenti;
create trigger magazzino_scorta_minima after insert on public.magazzino_movimenti for each row when (new.tipo = 'scarico') execute function public.trg_scorta_dopo_scarico();
