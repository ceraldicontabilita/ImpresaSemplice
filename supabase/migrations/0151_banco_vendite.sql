-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: vendite al banco = mandati al banco − avanzi (decisione del titolare).
-- Tabelle banco_invii (passaggi manuali dalle riserve) e banco_vendite (venduti per giorno, ricetta, unità; scarto = mandati − venduti);
-- viste banco_giornata (produzioni «al banco» + passaggi), banco_giornata_elenco, banco_vendite_elenco (con categoria e prezzo banco);
-- RPC banco_invia, banco_invio_annulla, banco_chiusura_registra (oltre i mandati o data futura = errore; si può chiudere anche il giorno dopo; riregistrare corregge).
-- Provata con rollback: 10 mandati, 8 venduti → scarto 2; correzione a 9 → scarto 1.
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113081305) ──
-- Vendite al banco ricavate da ciò che si manda e da ciò che avanza (decisione del titolare, 13/11/2026):
-- mandati al banco (produzioni «al banco» + passaggi dalle riserve) meno gli avanzi smaltiti la sera o il giorno dopo = venduti.
-- Il titolare registra i «venduti» di ogni prodotto; lo scarto è mandati − venduti. Da qui: classifica, scarto medio, media giornaliera e mensile.
create table if not exists public.banco_invii (
  id bigserial primary key,
  data date not null,
  ricetta_id uuid not null references public.ricette(id),
  quantita numeric not null check (quantita > 0),
  unita text not null check (unita in ('pz', 'kg')),
  origine text not null check (origine in ('riserve', 'manuale')),
  chiave uuid not null unique,
  operatore text,
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);
create table if not exists public.banco_vendite (
  data date not null,
  ricetta_id uuid not null references public.ricette(id),
  unita text not null check (unita in ('pz', 'kg')),
  mandati numeric not null,
  venduti numeric not null check (venduti >= 0),
  scarto numeric not null check (scarto >= 0),
  nota text,
  operatore text,
  registrato_il timestamptz not null default now(),
  primary key (data, ricetta_id, unita),
  check (venduti + scarto = mandati)
);
alter table public.banco_invii enable row level security;
alter table public.banco_vendite enable row level security;
create policy lettura_ammessi on public.banco_invii for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.banco_vendite for select to authenticated using ((select public.ammesso()));
revoke all on public.banco_invii, public.banco_vendite from anon;
revoke insert, update, delete, truncate on public.banco_invii, public.banco_vendite from authenticated;
grant select on public.banco_invii, public.banco_vendite to authenticated;

-- Ciò che è andato al banco in un giorno: produzioni «al banco» + passaggi registrati.
create or replace view public.banco_giornata with (security_invoker = true) as
select data, ricetta_id, unita, sum(quantita) as mandati from (
  select i.data, i.ricetta_id, i.unita, i.quantita from public.banco_invii i where i.annullato_il is null
  union all
  select p.data_produzione, p.ricetta_id, p.unita, p.quantita from public.produzioni p where p.stato = 'registrata' and p.destinazione = 'banco') u
group by data, ricetta_id, unita;

create or replace view public.banco_giornata_elenco with (security_invoker = true) as
select g.data, g.ricetta_id, r.nome as ricetta, g.unita, g.mandati, v.venduti, v.scarto, v.nota, (v.data is not null) as chiuso
from public.banco_giornata g join public.ricette r on r.id = g.ricetta_id
left join public.banco_vendite v on v.data = g.data and v.ricetta_id = g.ricetta_id and v.unita = g.unita;
grant select on public.banco_giornata, public.banco_giornata_elenco to authenticated;
revoke all on public.banco_giornata, public.banco_giornata_elenco from anon;

create or replace function public.banco_invia(p_ricetta uuid, p_quantita numeric, p_unita text, p_data date, p_origine text, p_chiave uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 or p_quantita <> round(p_quantita, 3) then raise exception 'la quantità deve essere positiva (al massimo tre decimali)'; end if;
  if p_unita not in ('pz', 'kg') then raise exception 'unità non valida'; end if;
  if p_origine not in ('riserve', 'manuale') then raise exception 'origine non valida'; end if;
  if p_data is null or p_data > (now() at time zone 'Europe/Rome')::date then raise exception 'la data non può essere nel futuro'; end if;
  if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
  if not exists (select 1 from public.ricette where id = p_ricetta) then raise exception 'ricetta inesistente'; end if;
  if exists (select 1 from public.banco_invii where chiave = p_chiave) then return jsonb_build_object('esito', 'gia_registrato'); end if;
  insert into public.banco_invii (data, ricetta_id, quantita, unita, origine, chiave, operatore)
  values (p_data, p_ricetta, p_quantita, p_unita, p_origine, p_chiave, coalesce(auth.jwt()->>'email', 'sistema')) returning id into v_id;
  return jsonb_build_object('esito', 'registrato', 'id', v_id);
end $$;
revoke all on function public.banco_invia(uuid, numeric, text, date, text, uuid) from public, anon;
grant execute on function public.banco_invia(uuid, numeric, text, date, text, uuid) to authenticated;

create or replace function public.banco_invio_annulla(p_id bigint, p_motivo text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'scrivi perché annulli'; end if;
  update public.banco_invii set annullato_il = now(), annullato_motivo = btrim(p_motivo) where id = p_id and annullato_il is null;
  if not found then raise exception 'invio inesistente o già annullato'; end if;
end $$;
revoke all on function public.banco_invio_annulla(bigint, text) from public, anon;
grant execute on function public.banco_invio_annulla(bigint, text) to authenticated;

-- Il titolare dice quanti ne ha venduti: lo scarto è la differenza. Si può registrare la sera stessa o il giorno dopo; riregistrare corregge.
create or replace function public.banco_chiusura_registra(p_data date, p_ricetta uuid, p_unita text, p_venduti numeric, p_nota text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_mand numeric;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_data is null or p_data > (now() at time zone 'Europe/Rome')::date then raise exception 'la data non può essere nel futuro'; end if;
  if p_venduti is null or p_venduti < 0 or p_venduti <> round(p_venduti, 3) then raise exception 'scrivi quanti ne hai venduti (zero o più)'; end if;
  select mandati into v_mand from public.banco_giornata where data = p_data and ricetta_id = p_ricetta and unita = p_unita;
  if v_mand is null then raise exception 'in quel giorno non risulta nessun invio al banco di questo prodotto'; end if;
  if p_venduti > v_mand then raise exception 'ne hai venduti più di quanti ne hai mandati (%): registra prima il passaggio mancante', v_mand; end if;
  insert into public.banco_vendite (data, ricetta_id, unita, mandati, venduti, scarto, nota, operatore)
  values (p_data, p_ricetta, p_unita, v_mand, p_venduti, v_mand - p_venduti, nullif(btrim(p_nota), ''), coalesce(auth.jwt()->>'email', 'sistema'))
  on conflict (data, ricetta_id, unita) do update set mandati = excluded.mandati, venduti = excluded.venduti, scarto = excluded.scarto, nota = excluded.nota,
    operatore = excluded.operatore, registrato_il = now();
  return jsonb_build_object('esito', 'registrato', 'mandati', v_mand, 'venduti', p_venduti, 'scarto', v_mand - p_venduti);
end $$;
revoke all on function public.banco_chiusura_registra(date, uuid, text, numeric, text) from public, anon;
grant execute on function public.banco_chiusura_registra(date, uuid, text, numeric, text) to authenticated;

-- Per le analitiche: ogni riga chiusa con ricetta, categoria del Menu e prezzo banco.
create or replace view public.banco_vendite_elenco with (security_invoker = true) as
select v.data, v.ricetta_id, r.nome as ricetta, v.unita, v.mandati, v.venduti, v.scarto,
       coalesce(c.nome, 'Senza categoria') as categoria, p.prezzo_banco
from public.banco_vendite v join public.ricette r on r.id = v.ricetta_id
left join public.prodotti p on p.ricetta_id = v.ricetta_id left join public.menu_categorie c on c.id = p.categoria_id;
grant select on public.banco_vendite_elenco to authenticated;
revoke all on public.banco_vendite_elenco from anon;
