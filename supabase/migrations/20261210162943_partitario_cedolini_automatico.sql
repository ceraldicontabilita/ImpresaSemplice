-- Cedolini nel partitario stipendi in automatico (decisione del titolare del 10/12/2026).
-- Fino a oggi le righe «cedolino» del partitario le scrivevano solo migrazioni una tantum: l'ultima del 23/11,
-- per cui i cedolini letti dopo (10 di novembre 2026) restavano fuori dalla contabilità.
-- Ora ogni cedolino del perimetro entra appena è registrato o aggiornato:
--   da gennaio 2023 per tutti; dicembre 2022 solo per l'elenco `cedolini_da_12_2022` (Ceraldi Vincenzo e Valerio).
-- Una riga già collegata al cedolino, o dello stesso mese e tipo per la stessa persona, non si duplica
-- e non si riscrive: correzioni e firme a mano restano come sono.
create or replace function public.partitario_da_cedolino(p_cedolino uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  c record; v_eccezioni text[]; v_rif text; v_data date; v_id bigint;
begin
  select * into c from public.cedolini where id = p_cedolino;
  if not found then return 'cedolino non trovato'; end if;
  if c.netto is null or c.anno is null or c.mese is null or c.tipo is null then return 'dati del cedolino incompleti'; end if;
  select string_to_array(valore, ',') into v_eccezioni from public.impostazioni where chiave = 'cedolini_da_12_2022';
  if (c.anno, c.mese) < (2023, 1)
     and not ((c.anno, c.mese) = (2022, 12) and c.codice_fiscale = any (coalesce(v_eccezioni, '{}'))) then
    return 'fuori perimetro';
  end if;
  v_rif := c.tipo || ' ' || lpad(c.mese::text, 2, '0') || '/' || c.anno;
  v_data := (make_date(c.anno, c.mese, 1) + interval '1 month - 1 day')::date;
  select id into v_id from public.partitario_stipendi where cedolino_id = c.id;
  if v_id is not null then return 'già nel partitario'; end if;
  -- una riga dello stesso mese e tipo già scritta senza collegamento (vecchi import) non si duplica
  if exists (select 1 from public.partitario_stipendi
              where tipo = 'cedolino' and riferimento = v_rif and cedolino_id is null
                and (dipendente_id = c.dipendente_id or upper(dipendente) = upper(c.nominativo))) then
    return 'riga dello stesso mese già presente senza collegamento';
  end if;
  insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, cedolino_id, storico, dipendente_id)
  values (upper(c.nominativo), v_data, 'cedolino', v_rif, c.netto, c.id, false, c.dipendente_id);
  return 'inserito';
end
$$;
revoke all on function public.partitario_da_cedolino(uuid) from public, anon, authenticated;

create or replace function public.partitario_da_cedolino_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.partitario_da_cedolino(new.id);
  return new;
end
$$;
revoke all on function public.partitario_da_cedolino_trigger() from public, anon, authenticated;

drop trigger if exists partitario_da_cedolino on public.cedolini;
create trigger partitario_da_cedolino
  after insert or update of netto, anno, mese, tipo, codice_fiscale on public.cedolini
  for each row execute function public.partitario_da_cedolino_trigger();

-- Recupero dei cedolini del perimetro già letti ma non ancora nel partitario.
select public.partitario_da_cedolino(c.id)
  from public.cedolini c
 where not exists (select 1 from public.partitario_stipendi p where p.cedolino_id = c.id)
   and (c.anno, c.mese) >= (2022, 12);
