-- Albergatore › Ricarica con bonifico: un clic in più con lo stesso importo non crea un altro ordine (si riusa quello in attesa degli ultimi 14 giorni).
-- I doppioni già creati da clic ripetuti si annullano (con nota, senza cancellare), tenendo la prima richiesta per struttura e importo.
-- (testo completo della funzione e dell'aggiornamento applicati al database con la migrazione 0130)
create or replace function public.bb_ricarica_prepara_bonifico(p_struttura uuid, p_importo numeric)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_min numeric; v_max numeric; v_id uuid; v_codice text; v_iban text; i integer := 0; v_ex record;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  if p_importo is null or p_importo <> round(p_importo, 2) or p_importo < v_min or p_importo > v_max then
    raise exception 'importo non ammesso: da % a % euro, al centesimo', v_min, v_max;
  end if;
  select iban into v_iban from public.conti where iban = 'IT13X0503403406000000005462';
  perform pg_advisory_xact_lock(hashtext('bb_bonifico_' || p_struttura::text));
  select id, codice into v_ex from public.bb_ricariche
   where struttura_id = p_struttura and metodo = 'bonifico' and stato = 'in_attesa' and importo = p_importo and creato_il > now() - interval '14 days'
   order by creato_il limit 1;
  if found then
    return jsonb_build_object('ricarica_id', v_ex.id, 'codice', v_ex.codice, 'importo', p_importo, 'iban', v_iban, 'causale', 'Ricarica colazioni ' || v_ex.codice, 'gia_creata', true);
  end if;
  loop
    v_codice := 'RICB' || (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '') from generate_series(1, 6));
    begin
      insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente, stato, codice)
      values (p_struttura, p_importo, 'bonifico', 'live', 'in_attesa', v_codice) returning id into v_id;
      exit;
    exception when unique_violation then i := i + 1; if i > 5 then raise; end if;
    end;
  end loop;
  return jsonb_build_object('ricarica_id', v_id, 'codice', v_codice, 'importo', p_importo, 'iban', v_iban,
    'causale', 'Ricarica colazioni ' || v_codice);
end $$;
revoke all on function public.bb_ricarica_prepara_bonifico(uuid, numeric) from public, anon, authenticated;

update public.bb_ricariche r set stato = 'annullata', nota = 'doppione generato da clic ripetuti (stesso importo già in attesa)', aggiornato_il = now()
where r.metodo = 'bonifico' and r.stato = 'in_attesa'
  and exists (select 1 from public.bb_ricariche p where p.struttura_id = r.struttura_id and p.metodo = 'bonifico' and p.stato = 'in_attesa' and p.importo = r.importo
              and (p.creato_il, p.id) < (r.creato_il, r.id));
