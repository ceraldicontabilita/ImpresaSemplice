-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: tabella smaltimenti (motivo: scadenza, errore, danno, qualità, avanzo, altro con nota),
-- smaltimento_registra(riga, quantità, motivo, nota, chiave): scarica il lotto scelto (movimento manuale), calcola il valore perso (quantità × prezzo di fattura), idempotente;
-- smaltimento_annulla(id, motivo): storno, il prodotto torna in magazzino. Provata con rollback: giacenza 5 → 4 → 5, ripetizione = «già registrato», troppa quantità rifiutata, «altro» senza nota rifiutato.
-- Il trigger delle scorte minime scatta anche sugli smaltimenti (sotto soglia → carrello automatico).
-- (Il trigger delle scorte minime non compare nel SQL qui sotto: non è in questa migrazione.)
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113081001) ──
-- Smaltimenti (spreco) con motivo: scadenza, errore, danno, qualità, avanzo, altro. Scaricano il lotto scelto dal magazzino (movimento manuale),
-- registrano il valore perso (quantità × prezzo di fattura) e si possono annullare con motivo (storno). Idempotenti con chiave.
create table if not exists public.smaltimenti (
  id bigserial primary key,
  riga_id bigint not null references public.fatture_righe(id),
  descrizione text not null,
  fornitore text,
  fattura text,
  data_fattura date,
  nome_nostro_id uuid references public.nomi_nostri(id),
  quantita numeric not null check (quantita > 0),
  unita text,
  motivo text not null check (motivo in ('scadenza', 'errore', 'danno', 'qualita', 'avanzo', 'altro')),
  nota text,
  valore numeric(12,2),
  chiave uuid not null unique,
  operatore text,
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null)),
  check (motivo <> 'altro' or btrim(coalesce(nota, '')) <> '')
);
alter table public.smaltimenti enable row level security;
create policy lettura_ammessi on public.smaltimenti for select to authenticated using ((select public.ammesso()));
revoke all on public.smaltimenti from anon;
revoke insert, update, delete, truncate on public.smaltimenti from authenticated;
grant select on public.smaltimenti to authenticated;

create or replace function public.smaltimento_registra(p_riga bigint, p_quantita numeric, p_motivo text, p_nota text, p_chiave uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare l record; v_prezzo numeric; v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 or p_quantita <> round(p_quantita, 3) then raise exception 'la quantità deve essere positiva (al massimo tre decimali)'; end if;
  if p_motivo not in ('scadenza', 'errore', 'danno', 'qualita', 'avanzo', 'altro') then raise exception 'scegli il motivo'; end if;
  if p_motivo = 'altro' and btrim(coalesce(p_nota, '')) = '' then raise exception 'con il motivo «altro» scrivi una nota'; end if;
  if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
  if exists (select 1 from public.smaltimenti where chiave = p_chiave) then return jsonb_build_object('esito', 'gia_registrato'); end if;
  perform pg_advisory_xact_lock(hashtext('smaltimento_' || p_riga::text));
  select * into l from public.magazzino_lotti where riga_id = p_riga;
  if not found then raise exception 'lotto inesistente'; end if;
  if l.giacenza is null or l.giacenza < p_quantita then
    return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', coalesce(l.giacenza, 0), 'unita', l.unita);
  end if;
  select prezzo_unitario into v_prezzo from public.fatture_righe where id = p_riga;
  insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore)
  values (p_riga, 'scarico', p_quantita, l.unita, 'manuale', 'smaltimento: ' || p_motivo, p_chiave, coalesce(auth.jwt()->>'email', 'sistema'));
  insert into public.smaltimenti (riga_id, descrizione, fornitore, fattura, data_fattura, nome_nostro_id, quantita, unita, motivo, nota, valore, chiave, operatore)
  values (p_riga, l.descrizione, l.fornitore, l.numero, l.data_fattura, l.nome_nostro_id, p_quantita, l.unita, p_motivo, nullif(btrim(p_nota), ''),
          case when v_prezzo is not null then round(p_quantita * v_prezzo, 2) end, p_chiave, coalesce(auth.jwt()->>'email', 'sistema'))
  returning id into v_id;
  return jsonb_build_object('esito', 'registrato', 'id', v_id, 'valore', (select valore from public.smaltimenti where id = v_id));
end $$;
revoke all on function public.smaltimento_registra(bigint, numeric, text, text, uuid) from public, anon;
grant execute on function public.smaltimento_registra(bigint, numeric, text, text, uuid) to authenticated;

create or replace function public.smaltimento_annulla(p_id bigint, p_motivo text) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.smaltimenti;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'scrivi perché annulli'; end if;
  select * into s from public.smaltimenti where id = p_id for update;
  if not found then raise exception 'smaltimento inesistente'; end if;
  if s.annullato_il is not null then raise exception 'già annullato'; end if;
  insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, operatore)
  values (s.riga_id, 'storno', s.quantita, s.unita, 'manuale', 'annullo smaltimento ' || s.id, coalesce(auth.jwt()->>'email', 'sistema'));
  update public.smaltimenti set annullato_il = now(), annullato_motivo = btrim(p_motivo) where id = p_id;
end $$;
revoke all on function public.smaltimento_annulla(bigint, text) from public, anon;
grant execute on function public.smaltimento_annulla(bigint, text) to authenticated;
