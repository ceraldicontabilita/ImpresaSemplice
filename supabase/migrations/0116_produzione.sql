-- Lotti › Produzione (regole del vecchio gestionale, capitoli «Ricette e produzione», «Magazzino e FIFO»).
--  • Una produzione = una ricetta, una quantità (kg o pezzi), una destinazione (banco / riserve / standard) e una modalità di conservazione
--    (frigo / congelatore / abbattitore / ambiente); ha un lotto interno P + AAMMGG + numero del giorno.
--  • Le dosi si ricavano da pezzi per dose (porzioni) e peso del pezzo della ricetta; le quantità degli ingredienti si intendono per «dosi base».
--  • Gli ingredienti si scaricano dal magazzino con lo stesso motore FIFO (magazzino_scarica) solo se l'unità è convertibile in modo certo
--    (g, kg, ml, cl, l, pz); il resto resta «da scaricare a mano». Ingredienti senza giacenza, senza nome nostro o senza quantità NON bloccano:
--    la produzione si registra e la riga è segnalata.
--  • Scadenza: la più breve tra le durate di conservazione degli ingredienti per quella modalità (massimo 90 giorni). Se anche un solo
--    ingrediente non ha una durata scritta dal titolare, la scadenza resta «da definire»: non si inventa.
--  • Lo stesso comando (request_id) non registra due volte. Nulla si cancella: l'annullamento fa lo storno degli scarichi e conserva il motivo.

create table if not exists public.conservazione_durate (
  nome_nostro_id uuid not null references public.nomi_nostri (id),
  modalita       text not null check (modalita in ('frigo','congelatore','abbattitore','ambiente')),
  giorni         integer not null check (giorni between 1 and 90),
  fonte          text not null default 'titolare',
  grado          text not null default 'deciso',
  aggiornata_il  timestamptz not null default now(),
  primary key (nome_nostro_id, modalita)
);

create table if not exists public.produzioni (
  id               bigserial primary key,
  request_id       uuid not null unique,
  ricetta_id       uuid not null references public.ricette (id),
  quantita         numeric(12,3) not null check (quantita > 0),
  unita            text not null check (unita in ('kg','pz')),
  dosi             numeric(14,4) not null,
  destinazione     text not null check (destinazione in ('banco','riserve','standard')),
  modalita         text not null check (modalita in ('frigo','congelatore','abbattitore','ambiente')),
  data_produzione  date not null,
  scadenza         date,
  scadenza_stato   text not null default 'da_definire' check (scadenza_stato in ('calcolata','da_definire')),
  lotto_codice     text not null unique,
  stato            text not null default 'registrata' check (stato in ('registrata','annullata')),
  annullata_motivo text,
  operatore        text,
  creato_il        timestamptz not null default now(),
  check ((stato = 'annullata') = (annullata_motivo is not null))
);

create table if not exists public.produzioni_ingredienti (
  id              bigserial primary key,
  produzione_id   bigint not null references public.produzioni (id),
  testo           text not null,
  nome_nostro_id  uuid references public.nomi_nostri (id),
  richiesto_base  numeric(16,3),
  famiglia        text,
  esito           text not null check (esito in ('scaricato','insufficiente','senza_nome','senza_quantita','non_convertibile','nessuna_unita','saltato')),
  scaricato_quantita numeric(14,3),
  scaricato_unita text
);
create index if not exists produzioni_ingredienti_prod on public.produzioni_ingredienti (produzione_id);

alter table public.magazzino_movimenti add column if not exists produzione_id bigint references public.produzioni (id);

alter table public.conservazione_durate enable row level security;
alter table public.produzioni enable row level security;
alter table public.produzioni_ingredienti enable row level security;
create policy lettura_ammessi on public.conservazione_durate for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.produzioni for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.produzioni_ingredienti for select to authenticated using (public.ammesso());
revoke all on public.conservazione_durate, public.produzioni, public.produzioni_ingredienti from anon;
grant select on public.conservazione_durate, public.produzioni, public.produzioni_ingredienti to authenticated;

-- Unità: famiglia e fattore verso l'unità base (g, ml, pezzi). Altre unità (CT, CF, confezioni…) non si convertono.
create or replace function public.unita_famiglia(u text) returns text language sql immutable set search_path = '' as $$
  select case lower(btrim(coalesce(u, '')))
    when 'kg' then 'massa' when 'kgm' then 'massa' when 'g' then 'massa' when 'gr' then 'massa' when 'grammi' then 'massa'
    when 'l' then 'volume' when 'lt' then 'volume' when 'litri' then 'volume' when 'ml' then 'volume' when 'cl' then 'volume' when 'dl' then 'volume'
    when 'pz' then 'pezzi' when 'pezzi' then 'pezzi' when 'pezzo' then 'pezzi' when 'nr' then 'pezzi' when 'n' then 'pezzi'
    else null end
$$;
create or replace function public.unita_fattore(u text) returns numeric language sql immutable set search_path = '' as $$
  select case lower(btrim(coalesce(u, '')))
    when 'kg' then 1000 when 'kgm' then 1000 when 'g' then 1 when 'gr' then 1 when 'grammi' then 1
    when 'l' then 1000 when 'lt' then 1000 when 'litri' then 1000 when 'ml' then 1 when 'cl' then 10 when 'dl' then 100
    when 'pz' then 1 when 'pezzi' then 1 when 'pezzo' then 1 when 'nr' then 1 when 'n' then 1
    else null end
$$;

-- Dosi per una quantità: pezzi / porzioni per dose, diviso le dosi base della ricetta; i kg passano dal peso del pezzo.
create or replace function public.produzione_dosi(p_ricetta uuid, p_quantita numeric, p_unita text) returns numeric
language plpgsql stable security definer set search_path = '' as $$
declare r record; v_pezzi numeric;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into r from public.ricette where id = p_ricetta;
  if not found then raise exception 'ricetta inesistente'; end if;
  if coalesce(r.porzioni, 0) <= 0 then raise exception 'la ricetta non ha i pezzi per dose (porzioni): completala prima'; end if;
  if p_unita = 'pz' then v_pezzi := p_quantita;
  else
    if coalesce(r.peso_pezzo_g, 0) <= 0 then raise exception 'la ricetta non ha il peso del pezzo: serve per produrre a chilogrammi'; end if;
    v_pezzi := p_quantita * 1000 / r.peso_pezzo_g;
  end if;
  return round(v_pezzi / r.porzioni / greatest(coalesce(r.dosi_base, 1), 0.0001), 4);
end $$;
revoke all on function public.produzione_dosi(uuid, numeric, text) from public, anon;
grant execute on function public.produzione_dosi(uuid, numeric, text) to authenticated;

-- Ingredienti con quantità in unità base, disponibilità in magazzino e durata di conservazione.
create or replace function public.produzione_righe(p_ricetta uuid, p_dosi numeric, p_modalita text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare i record; v_out jsonb := '[]'::jsonb; v_fam text; v_fatt numeric; v_q numeric; v_disp numeric; v_esito text; v_giorni integer; v_nome text;
        v_oggi date := (now() at time zone 'Europe/Rome')::date; v_limite date;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for i in select * from public.ricette_ingredienti where ricetta_id = p_ricetta order by ordine, id loop
    v_fam := public.unita_famiglia(i.unita); v_fatt := public.unita_fattore(i.unita); v_q := null; v_disp := null; v_giorni := null; v_nome := null;
    if i.nome_nostro_id is not null then
      select nome into v_nome from public.nomi_nostri where id = i.nome_nostro_id;
      select giorni into v_giorni from public.conservazione_durate where nome_nostro_id = i.nome_nostro_id and modalita = p_modalita;
    end if;
    if i.testo ~* '^\s*(acqua|ghiaccio)\M' then v_esito := 'saltato';
    elsif i.quantita is null then v_esito := 'senza_quantita';
    elsif i.unita is null or btrim(i.unita) = '' then v_esito := 'nessuna_unita';
    elsif v_fam is null then v_esito := 'non_convertibile';
    elsif i.nome_nostro_id is null then v_esito := 'senza_nome'; v_q := round(i.quantita * v_fatt * p_dosi, 3);
    else
      v_q := round(i.quantita * v_fatt * p_dosi, 3);
      v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
      select coalesce(sum(l.giacenza * public.unita_fattore(l.unita)), 0) into v_disp from public.magazzino_lotti l
       where l.nome_nostro_id = i.nome_nostro_id and public.unita_famiglia(l.unita) = v_fam and l.giacenza > 0 and l.data_fattura >= v_limite;
      v_esito := case when v_disp >= v_q then 'scaricato' else 'insufficiente' end;
    end if;
    v_out := v_out || jsonb_build_object('ingrediente_id', i.id, 'testo', i.testo, 'nome_nostro_id', i.nome_nostro_id, 'nome_nostro', v_nome,
      'richiesto_base', v_q, 'famiglia', v_fam, 'disponibile_base', v_disp, 'esito', v_esito, 'giorni', v_giorni);
  end loop;
  return v_out;
end $$;
revoke all on function public.produzione_righe(uuid, numeric, text) from public, anon;
grant execute on function public.produzione_righe(uuid, numeric, text) to authenticated;

-- Scadenza: la durata più breve (max 90 giorni) se tutti gli ingredienti non «saltati» hanno una durata; altrimenti da definire.
create or replace function public.produzione_scadenza(p_righe jsonb, p_data date) returns jsonb
language sql immutable set search_path = '' as $$
  with r as (select x from jsonb_array_elements(p_righe) x where x->>'esito' <> 'saltato')
  select case when (select count(*) from r) = 0 or exists (select 1 from r where (x->>'giorni') is null)
              then jsonb_build_object('stato', 'da_definire', 'scadenza', null)
              else jsonb_build_object('stato', 'calcolata', 'scadenza', (p_data + least(90, (select min((x->>'giorni')::int) from r)))::text) end
$$;

create or replace function public.produzione_anteprima(p_ricetta uuid, p_quantita numeric, p_unita text, p_modalita text, p_data date default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_dosi numeric; v_righe jsonb; v_data date := coalesce(p_data, (now() at time zone 'Europe/Rome')::date);
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_unita not in ('kg','pz') then raise exception 'unità non valida'; end if;
  if p_quantita is null or p_quantita <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  v_dosi := public.produzione_dosi(p_ricetta, p_quantita, p_unita);
  v_righe := public.produzione_righe(p_ricetta, v_dosi, p_modalita);
  return jsonb_build_object('dosi', v_dosi, 'ingredienti', v_righe, 'scadenza', public.produzione_scadenza(v_righe, v_data));
end $$;
revoke all on function public.produzione_anteprima(uuid, numeric, text, text, date) from public, anon;
grant execute on function public.produzione_anteprima(uuid, numeric, text, text, date) to authenticated;

create or replace function public.conservazione_salva(p_nome uuid, p_modalita text, p_giorni integer) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  insert into public.conservazione_durate (nome_nostro_id, modalita, giorni, fonte, grado, aggiornata_il)
  values (p_nome, p_modalita, p_giorni, coalesce(auth.jwt()->>'email', 'titolare'), 'deciso', now())
  on conflict (nome_nostro_id, modalita) do update set giorni = excluded.giorni, fonte = excluded.fonte, aggiornata_il = now();
end $$;
revoke all on function public.conservazione_salva(uuid, text, integer) from public, anon;
grant execute on function public.conservazione_salva(uuid, text, integer) to authenticated;

create or replace function public.produzione_registra(p_request uuid, p_ricetta uuid, p_quantita numeric, p_unita text, p_destinazione text, p_modalita text, p_data date default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_exist public.produzioni; v_data date := coalesce(p_data, (now() at time zone 'Europe/Rome')::date);
        v_dosi numeric; v_righe jsonb; v_sc jsonb; v_n integer; v_lotto text; v_id bigint; x jsonb; v_esito text; v_unita text; v_q numeric; v_fatt numeric; v_res jsonb;
        v_chiave uuid;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into v_exist from public.produzioni where request_id = p_request;
  if found then return jsonb_build_object('esito', 'gia_registrata', 'id', v_exist.id, 'lotto', v_exist.lotto_codice); end if;
  if p_unita not in ('kg','pz') then raise exception 'unità non valida'; end if;
  if p_quantita is null or p_quantita <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  if p_unita = 'pz' and p_quantita <> trunc(p_quantita) then raise exception 'i pezzi sono numeri interi'; end if;
  if p_destinazione not in ('banco','riserve','standard') then raise exception 'destinazione non valida'; end if;
  if p_modalita not in ('frigo','congelatore','abbattitore','ambiente') then raise exception 'modalità non valida'; end if;
  perform pg_advisory_xact_lock(hashtext('produzione_' || v_data::text));
  v_dosi := public.produzione_dosi(p_ricetta, p_quantita, p_unita);
  v_righe := public.produzione_righe(p_ricetta, v_dosi, p_modalita);
  v_sc := public.produzione_scadenza(v_righe, v_data);
  select count(*) + 1 into v_n from public.produzioni where data_produzione = v_data;
  v_lotto := 'P' || to_char(v_data, 'YYMMDD') || '-' || lpad(v_n::text, 3, '0');
  insert into public.produzioni (request_id, ricetta_id, quantita, unita, dosi, destinazione, modalita, data_produzione, scadenza, scadenza_stato, lotto_codice, operatore)
  values (p_request, p_ricetta, p_quantita, p_unita, v_dosi, p_destinazione, p_modalita, v_data, nullif(v_sc->>'scadenza', '')::date, v_sc->>'stato', v_lotto, coalesce(auth.jwt()->>'email', 'sistema'))
  returning id into v_id;
  for x in select * from jsonb_array_elements(v_righe) loop
    v_esito := x->>'esito'; v_unita := null; v_q := null;
    if v_esito = 'scaricato' then
      -- unità del lotto con più giacenza nella stessa famiglia
      select l.unita into v_unita from public.magazzino_lotti l
       where l.nome_nostro_id = (x->>'nome_nostro_id')::uuid and public.unita_famiglia(l.unita) = x->>'famiglia' and l.giacenza > 0
       group by l.unita order by sum(l.giacenza * public.unita_fattore(l.unita)) desc limit 1;
      v_fatt := public.unita_fattore(v_unita);
      v_q := greatest(0.001, round((x->>'richiesto_base')::numeric / v_fatt, 3));
      v_chiave := md5(p_request::text || '/' || (x->>'ingrediente_id'))::uuid;
      v_res := public.magazzino_scarica((x->>'nome_nostro_id')::uuid, v_q, v_unita, 'Produzione ' || v_lotto, v_chiave, 'fifo');
      if v_res->>'esito' in ('scaricato','gia_scaricato') then
        update public.magazzino_movimenti set produzione_id = v_id where chiave = v_chiave and produzione_id is null;
      else v_esito := 'insufficiente'; v_q := null; v_unita := null; end if;
    end if;
    insert into public.produzioni_ingredienti (produzione_id, testo, nome_nostro_id, richiesto_base, famiglia, esito, scaricato_quantita, scaricato_unita)
    values (v_id, x->>'testo', nullif(x->>'nome_nostro_id', '')::uuid, nullif(x->>'richiesto_base', '')::numeric, x->>'famiglia', v_esito, v_q, v_unita);
  end loop;
  return jsonb_build_object('esito', 'registrata', 'id', v_id, 'lotto', v_lotto, 'scadenza', v_sc);
end $$;
revoke all on function public.produzione_registra(uuid, uuid, numeric, text, text, text, date) from public, anon;
grant execute on function public.produzione_registra(uuid, uuid, numeric, text, text, text, date) to authenticated;

create or replace function public.produzione_annulla(p_id bigint, p_motivo text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_p public.produzioni; m record; n integer := 0;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'scrivi il motivo dell''annullamento'; end if;
  select * into v_p from public.produzioni where id = p_id for update;
  if not found then raise exception 'produzione inesistente'; end if;
  if v_p.stato = 'annullata' then return jsonb_build_object('esito', 'gia_annullata'); end if;
  for m in select * from public.magazzino_movimenti where produzione_id = p_id and tipo = 'scarico' loop
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, operatore, produzione_id)
    values (m.riga_id, 'storno', m.quantita, m.unita, 'manuale', 'Storno produzione ' || v_p.lotto_codice, coalesce(auth.jwt()->>'email', 'sistema'), p_id);
    n := n + 1;
  end loop;
  update public.produzioni set stato = 'annullata', annullata_motivo = btrim(p_motivo) where id = p_id;
  return jsonb_build_object('esito', 'annullata', 'storni', n);
end $$;
revoke all on function public.produzione_annulla(bigint, text) from public, anon;
grant execute on function public.produzione_annulla(bigint, text) to authenticated;
