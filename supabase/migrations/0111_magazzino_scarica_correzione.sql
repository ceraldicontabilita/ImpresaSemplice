-- Un solo scarico di magazzino. p_chiave = identità del comando (stesso comando = nessun secondo scarico).
create or replace function public.magazzino_scarica(p_nome_nostro uuid, p_quantita numeric, p_unita text, p_origine text, p_chiave uuid, p_metodo text default 'fifo') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_nome text; v_limite date; v_resto numeric := p_quantita; l record; v_prendo numeric; v_mov jsonb := '[]'::jsonb; v_disp numeric; v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 or p_quantita <> round(p_quantita, 3) then raise exception 'la quantità deve essere positiva (al massimo tre decimali)'; end if;
  if btrim(coalesce(p_origine, '')) = '' then raise exception 'indica l''origine dello scarico'; end if;
  if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
  if p_metodo not in ('fifo','manuale') then raise exception 'metodo non valido'; end if;
  if exists (select 1 from public.magazzino_movimenti where chiave = p_chiave and tipo = 'scarico') then
    return jsonb_build_object('esito', 'gia_scaricato');
  end if;
  select nome into v_nome from public.nomi_nostri where id = p_nome_nostro;
  if v_nome is null then raise exception 'nome nostro inesistente'; end if;
  perform pg_advisory_xact_lock(hashtext('magazzino_' || p_nome_nostro::text));
  v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
  select coalesce(sum(giacenza), 0) into v_disp from public.magazzino_lotti
   where nome_nostro_id = p_nome_nostro and unita is not distinct from p_unita and giacenza > 0 and data_fattura >= v_limite;
  if v_disp < p_quantita then
    return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_disp, 'richiesta', p_quantita, 'unita', p_unita);
  end if;
  for l in select riga_id, giacenza from public.magazzino_lotti
            where nome_nostro_id = p_nome_nostro and unita is not distinct from p_unita and giacenza > 0 and data_fattura >= v_limite
            order by data_fattura, riga_id loop
    exit when v_resto <= 0;
    v_prendo := least(l.giacenza, v_resto);
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore)
    values (l.riga_id, 'scarico', v_prendo, p_unita, p_metodo, btrim(p_origine), p_chiave, coalesce(auth.jwt()->>'email', 'sistema'));
    v_resto := v_resto - v_prendo;
    v_mov := v_mov || jsonb_build_object('riga_id', l.riga_id, 'quantita', v_prendo);
  end loop;
  return jsonb_build_object('esito', 'scaricato', 'movimenti', v_mov);
end $$;
revoke all on function public.magazzino_scarica(uuid, numeric, text, text, uuid, text) from public, anon;
grant execute on function public.magazzino_scarica(uuid, numeric, text, text, uuid, text) to authenticated;
