-- 0645: «Associa a» del Fascicolo paghe passa l'id della persona (dipendente_id), non il nome (titolare 23/11/2026: «parti dalle altre pagine per nome»).
-- Nuova versione della funzione con p_dipendente_id uuid; quella con il nome resta (non si cancella). Stessi controlli e stessa riga nel partitario,
-- ma la persona si trova per id e dipendente_id viene scritto subito.
create or replace function public.partitario_associa_bonifico(p_movimento bigint, p_dipendente_id uuid, p_natura text default null)
returns bigint language plpgsql security definer set search_path = public as $fn$
declare m public.movimenti_banca%rowtype; v_nom text; v_id bigint; v_nat text := nullif(btrim(coalesce(p_natura, '')), '');
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select * into m from public.movimenti_banca where id = p_movimento;
  if not found or m.importo >= 0 then raise exception 'il movimento non è un pagamento in uscita'; end if;
  if exists (select 1 from public.partitario_stipendi where movimento_id = p_movimento) then raise exception 'questo bonifico è già nel partitario'; end if;
  select nominativo into v_nom from public.dipendenti where id = p_dipendente_id;
  if v_nom is null then raise exception 'persona non trovata in anagrafica'; end if;
  if v_nat is not null and v_nat not in ('stipendio', 'acconto', 'saldo', 'TFR', 'tredicesima', 'rimborso', 'altro') then raise exception 'natura non valida'; end if;
  insert into public.partitario_stipendi (dipendente, dipendente_id, data, tipo, riferimento, importo, movimento_id, nota, natura, natura_fonte)
  values (upper(v_nom), p_dipendente_id, m.data_contabile, 'acconto', 'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'), -m.importo, p_movimento,
          'associato dal titolare dal movimento di banca (' || left(m.descrizione, 80) || ')', v_nat, case when v_nat is not null then 'dichiarata dal titolare' end)
  returning id into v_id;
  return v_id;
end $fn$;
revoke all on function public.partitario_associa_bonifico(bigint, uuid, text) from public, anon;
grant execute on function public.partitario_associa_bonifico(bigint, uuid, text) to authenticated;
