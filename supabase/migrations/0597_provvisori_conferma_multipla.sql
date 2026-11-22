-- 0597: Provvisori, conferma multipla (voce 6, seguito di 0595)
-- Più fatture insieme: «pagate in cassa» (importo = quanto resta, data di ogni fattura, oggi o una data scelta, motivo se la data non è oggi)
-- oppure «attendi la banca» / «da decidere». Ogni fattura va per conto suo: una che non passa non ferma le altre.
create or replace function public.provvisorio_conferma_cassa_multipla(p_fatture uuid[], p_data date, p_motivo text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  f uuid; v_resta numeric; v_fdata date; v_stato text; v_id bigint; v_data date;
  ok jsonb := '[]'::jsonb; ko jsonb := '[]'::jsonb;
  v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_fatture is null or cardinality(p_fatture) = 0 then raise exception 'Scegli almeno una fattura'; end if;
  if cardinality(p_fatture) > 60 then raise exception 'Al massimo 60 fatture per volta'; end if;
  foreach f in array p_fatture loop
    begin
      select round(c.dovuto - c.collegato - c.dichiarato, 2), c.data, c.stato into v_resta, v_fdata, v_stato
        from public.fatture_pagamento_controllo c where c.id = f;
      if v_resta is null then raise exception 'Fattura non trovata'; end if;
      if v_stato = 'pagata_in_parte' then raise exception 'Pagata solo in parte: si conferma da sola, con l''importo giusto'; end if;
      v_data := coalesce(p_data, v_fdata);
      v_id := public.provvisorio_conferma_cassa(f, v_data, v_resta, p_motivo);
      ok := ok || jsonb_build_object('fattura', f, 'id', v_id, 'importo', v_resta);
    exception when others then
      ko := ko || jsonb_build_object('fattura', f, 'motivo', sqlerrm);
    end;
  end loop;
  return jsonb_build_object('confermate', ok, 'scartate', ko);
end $$;

create or replace function public.provvisorio_decidi_multipla(p_fatture uuid[], p_esito text, p_nota text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare f uuid; ok int := 0; ko jsonb := '[]'::jsonb;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_fatture is null or cardinality(p_fatture) = 0 then raise exception 'Scegli almeno una fattura'; end if;
  if cardinality(p_fatture) > 200 then raise exception 'Al massimo 200 fatture per volta'; end if;
  foreach f in array p_fatture loop
    begin
      perform public.provvisorio_decidi(f, p_esito, p_nota); ok := ok + 1;
    exception when others then
      ko := ko || jsonb_build_object('fattura', f, 'motivo', sqlerrm);
    end;
  end loop;
  return jsonb_build_object('registrate', ok, 'scartate', ko);
end $$;
