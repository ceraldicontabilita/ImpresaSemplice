-- Ordini ai fornitori sul database di ImpresaSemplice (scelta A del titolare, 13/11/2026): catalogo e prezzi dalle fatture, carrello per fornitore,
-- invio dell'ordine (WhatsApp, email o telefono) con i contatti della scheda fornitore, storico, lavagna delle richieste, confronto dei prezzi.
--  • Prezzi: solo quelli scritti nelle fatture (prezzo unitario dell'ultima fattura); confronto per kg / litro / pezzo solo quando la descrizione lo permette (confezione_base).
--  • Nulla si cancella: una riga tolta dal carrello si segna «rimossa», un ordine si annulla con motivo, una richiesta cambia stato.
create or replace function public.prezzo_confronto(p_descr text, p_unita text, p_prezzo numeric) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare m jsonb; b jsonb; mp jsonb; v jsonb;
begin
  if p_prezzo is null or p_prezzo <= 0 then return null; end if;
  b := public.lotto_base(p_descr, p_unita, 'massa');
  if b is not null then return jsonb_build_object('valore', round(p_prezzo / (b->>'base')::numeric * 1000, 4), 'unita', '€/kg'); end if;
  mp := public.lotto_base(p_descr, p_unita, 'pezzi'); v := public.lotto_base(p_descr, p_unita, 'volume');
  if v is not null and mp is not null and (mp->>'base')::numeric > 1 then return jsonb_build_object('valore', round(p_prezzo / (mp->>'base')::numeric, 4), 'unita', '€/pz'); end if;
  if v is not null then return jsonb_build_object('valore', round(p_prezzo / (v->>'base')::numeric * 1000, 4), 'unita', '€/l'); end if;
  if mp is not null then return jsonb_build_object('valore', round(p_prezzo / (mp->>'base')::numeric, 4), 'unita', '€/pz'); end if;
  return null;
end $$;

create or replace view public.ordini_prezzi_ultimi with (security_invoker = true) as
select x.soggetto_id, x.chiave, x.descrizione, x.unita, x.prezzo_unitario, x.data_fattura, x.fattura, x.nome_nostro_id,
       (c.j->>'valore')::numeric as prezzo_confronto, c.j->>'unita' as unita_confronto
from (
  select distinct on (f.soggetto_id, public.lotti_chiave(fr.descrizione)) f.soggetto_id, public.lotti_chiave(fr.descrizione) as chiave,
         btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione, public.unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) as unita,
         fr.prezzo_unitario, f.data as data_fattura, f.numero as fattura,
         (select af.nome_nostro_id from public.articoli_fornitore af where af.soggetto_id = f.soggetto_id and af.chiave = public.lotti_chiave(fr.descrizione)) as nome_nostro_id
  from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id
  where f.verso = 'ricevuta' and f.data >= date '2025-01-01' and not coalesce(f.nota_credito, false) and coalesce(fr.prezzo_unitario, 0) > 0 and public.lotti_chiave(fr.descrizione) is not null
  order by f.soggetto_id, public.lotti_chiave(fr.descrizione), f.data desc, fr.id desc
) x
cross join lateral (select public.prezzo_confronto(x.descrizione, x.unita, x.prezzo_unitario) as j) c;
revoke all on public.ordini_prezzi_ultimi from anon;
grant select on public.ordini_prezzi_ultimi to authenticated;

create table if not exists public.ordini (
  id bigserial primary key, soggetto_id uuid not null references public.soggetti (id), stato text not null default 'inviato' check (stato in ('inviato','annullato')),
  canale text not null check (canale in ('whatsapp','email','telefono','altro')), nota text, testo text, totale_stimato numeric, creato_da text, creato_il timestamptz not null default now(), annullato_motivo text
);
create table if not exists public.ordini_righe (
  id bigserial primary key, ordine_id bigint not null references public.ordini (id), articolo_chiave text, descrizione text not null, quantita numeric not null check (quantita > 0), unita text, prezzo_unitario numeric, nota text
);
create table if not exists public.ordini_carrello (
  id bigserial primary key, soggetto_id uuid not null references public.soggetti (id), articolo_chiave text, descrizione text not null, quantita numeric not null check (quantita > 0), unita text,
  prezzo_unitario numeric, nota text, aggiunto_da text, aggiunto_il timestamptz not null default now(), ordine_id bigint references public.ordini (id), rimossa_il timestamptz
);
create unique index if not exists ordini_carrello_attivo on public.ordini_carrello (soggetto_id, articolo_chiave) where ordine_id is null and rimossa_il is null and articolo_chiave is not null;
create table if not exists public.ordini_richieste (
  id bigserial primary key, testo text not null check (btrim(testo) <> ''), quantita text, reparto text, richiesto_da text, stato text not null default 'nuova' check (stato in ('nuova','in_carrello','evasa','scartata')),
  nota text, creato_da text, creato_il timestamptz not null default now(), aggiornato_il timestamptz not null default now()
);
do $$ declare t text; begin
  foreach t in array array['ordini','ordini_righe','ordini_carrello','ordini_richieste'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using (public.ammesso())', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

create or replace function public.ordini_carrello_aggiungi(p_soggetto uuid, p_chiave text, p_descrizione text, p_unita text, p_quantita numeric, p_prezzo numeric, p_nota text default null) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 then raise exception 'la quantità deve essere maggiore di zero'; end if;
  if btrim(coalesce(p_descrizione, '')) = '' then raise exception 'manca la descrizione'; end if;
  if p_chiave is not null then
    update public.ordini_carrello set quantita = quantita + p_quantita, prezzo_unitario = coalesce(p_prezzo, prezzo_unitario)
     where soggetto_id = p_soggetto and articolo_chiave = p_chiave and ordine_id is null and rimossa_il is null returning id into v_id;
    if found then return v_id; end if;
  end if;
  insert into public.ordini_carrello (soggetto_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota, aggiunto_da)
  values (p_soggetto, p_chiave, btrim(p_descrizione), p_quantita, p_unita, p_prezzo, nullif(btrim(coalesce(p_nota, '')), ''), auth.jwt()->>'email') returning id into v_id;
  return v_id;
end $$;
create or replace function public.ordini_carrello_quantita(p_id bigint, p_quantita numeric) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 then update public.ordini_carrello set rimossa_il = now() where id = p_id and ordine_id is null and rimossa_il is null;
  else update public.ordini_carrello set quantita = p_quantita where id = p_id and ordine_id is null and rimossa_il is null; end if;
end $$;
create or replace function public.ordine_invia(p_soggetto uuid, p_canale text, p_nota text, p_testo text) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_id bigint; v_tot numeric;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_canale not in ('whatsapp','email','telefono','altro') then raise exception 'canale non valido'; end if;
  if not exists (select 1 from public.ordini_carrello where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null) then raise exception 'il carrello di questo fornitore è vuoto'; end if;
  select sum(quantita * prezzo_unitario) into v_tot from public.ordini_carrello where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null and prezzo_unitario is not null;
  insert into public.ordini (soggetto_id, canale, nota, testo, totale_stimato, creato_da) values (p_soggetto, p_canale, nullif(btrim(coalesce(p_nota, '')), ''), p_testo, v_tot, auth.jwt()->>'email') returning id into v_id;
  insert into public.ordini_righe (ordine_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota)
  select v_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota from public.ordini_carrello where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null order by id;
  update public.ordini_carrello set ordine_id = v_id where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null;
  return v_id;
end $$;
create or replace function public.ordine_annulla(p_id bigint, p_motivo text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'scrivi il motivo'; end if;
  update public.ordini set stato = 'annullato', annullato_motivo = btrim(p_motivo) where id = p_id and stato = 'inviato';
  if not found then raise exception 'ordine inesistente o già annullato'; end if;
end $$;
create or replace function public.richiesta_aggiungi(p_testo text, p_quantita text, p_reparto text, p_da text) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  insert into public.ordini_richieste (testo, quantita, reparto, richiesto_da, creato_da) values (btrim(p_testo), nullif(btrim(coalesce(p_quantita, '')), ''), nullif(btrim(coalesce(p_reparto, '')), ''), nullif(btrim(coalesce(p_da, '')), ''), auth.jwt()->>'email') returning id into v_id;
  return v_id;
end $$;
create or replace function public.richiesta_stato(p_id bigint, p_stato text, p_nota text default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_stato not in ('nuova','in_carrello','evasa','scartata') then raise exception 'stato non valido'; end if;
  update public.ordini_richieste set stato = p_stato, nota = coalesce(nullif(btrim(coalesce(p_nota, '')), ''), nota), aggiornato_il = now() where id = p_id;
end $$;
revoke all on function public.ordini_carrello_aggiungi(uuid, text, text, text, numeric, numeric, text), public.ordini_carrello_quantita(bigint, numeric), public.ordine_invia(uuid, text, text, text),
  public.ordine_annulla(bigint, text), public.richiesta_aggiungi(text, text, text, text), public.richiesta_stato(bigint, text, text) from public, anon;
grant execute on function public.ordini_carrello_aggiungi(uuid, text, text, text, numeric, numeric, text), public.ordini_carrello_quantita(bigint, numeric), public.ordine_invia(uuid, text, text, text),
  public.ordine_annulla(bigint, text), public.richiesta_aggiungi(text, text, text, text), public.richiesta_stato(bigint, text, text) to authenticated;
