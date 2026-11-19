-- 0439: foto di copertina del carnet; compilazione di un assegno già visto in banca (resta riconciliato solo se importo e foto ci sono) (19/11/2026).
create or replace function public.assegni_carnet_foto(p_carnet uuid, p_dove text, p_percorso text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.assegni_controllo();
  if p_dove = 'copertina' then update public.assegni_carnet set foto_copertina = p_percorso where id = p_carnet;
  elsif p_dove = 'pagina_iniziale' then update public.assegni_carnet set foto_pagina_iniziale = p_percorso where id = p_carnet;
  else raise exception 'Foto non valida'; end if;
end $$;

create or replace function public.assegno_emetti(p_id uuid, p_data_compilazione date, p_data_emissione date, p_importo numeric, p_beneficiario text, p_causale text default null, p_soggetto uuid default null, p_nota text default null)
returns text language plpgsql security definer set search_path = public as $$
declare a public.assegni; v_stato text; c public.assegni_carnet; v_banca numeric;
begin
  perform public.assegni_controllo();
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo in ('pagato_riconciliato','annullato','stornato','respinto','sostituito','archiviato','scaduto') then
    raise exception 'Questo assegno è «%»: i dati non si sovrascrivono (usa la rettifica, l''annullamento o il sostitutivo)', a.stato_ciclo; end if;
  if a.carnet_id is not null then select * into c from public.assegni_carnet where id = a.carnet_id; if c.stato in ('sospeso','annullato') then raise exception 'Il carnet è «%»: non si possono emettere assegni', c.stato; end if; end if;
  if p_importo is null or p_importo <= 0 or p_importo <> round(p_importo, 2) then raise exception 'L''importo deve essere positivo e al centesimo'; end if;
  if coalesce(trim(p_beneficiario), '') = '' then raise exception 'Il beneficiario è obbligatorio'; end if;
  if a.movimento_id is not null then
    -- assegno già addebitato in banca: i dati compilati devono coincidere con l'estratto conto
    select abs(importo) into v_banca from public.movimenti_banca where id = a.movimento_id;
    v_stato := case when v_banca is distinct from p_importo then 'da_verificare' when a.foto_fronte is null then 'documento_mancante' else 'pagato_riconciliato' end;
  else
    v_stato := case when p_data_emissione is null then 'compilato' when a.foto_fronte is null then 'documento_mancante' else 'in_attesa_banca' end;
  end if;
  perform set_config('assegni.motivo', 'compilazione', true);
  update public.assegni set importo = p_importo, beneficiario = trim(p_beneficiario), causale = p_causale, soggetto_id = coalesce(p_soggetto, soggetto_id), nota = p_nota,
         data_compilazione = coalesce(p_data_compilazione, current_date), data_emissione = p_data_emissione, data_consegna = coalesce(p_data_emissione, data_consegna),
         stato_ciclo = v_stato, stato = public.assegno_stato_vecchio(v_stato) where id = p_id;
  return v_stato;
end $$;

create or replace function public.assegno_foto(p_id uuid, p_lato text, p_percorso text) returns text language plpgsql security definer set search_path = public as $$
declare a public.assegni; v_stato text; v_banca numeric;
begin
  perform public.assegni_controllo();
  if p_lato not in ('fronte','retro') then raise exception 'Lato non valido'; end if;
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  perform set_config('assegni.motivo', 'foto ' || p_lato, true);
  if p_lato = 'fronte' then update public.assegni set foto_fronte = p_percorso where id = p_id; else update public.assegni set foto_retro = p_percorso where id = p_id; end if;
  select stato_ciclo into v_stato from public.assegni where id = p_id;
  if v_stato = 'documento_mancante' and p_lato = 'fronte' then
    perform set_config('assegni.motivo', 'foto aggiunta', true);
    if a.movimento_id is not null then
      select abs(importo) into v_banca from public.movimenti_banca where id = a.movimento_id;
      v_stato := case when a.importo is not distinct from v_banca then 'pagato_riconciliato' else 'da_verificare' end;
    else v_stato := 'in_attesa_banca'; end if;
    update public.assegni set stato_ciclo = v_stato, stato = public.assegno_stato_vecchio(v_stato) where id = p_id;
  end if;
  return v_stato;
end $$;

revoke all on function public.assegni_carnet_foto(uuid, text, text) from public, anon;
grant execute on function public.assegni_carnet_foto(uuid, text, text) to authenticated, service_role;
