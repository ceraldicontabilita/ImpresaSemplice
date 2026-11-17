-- 0282 · B&B: impostazioni modificabili dal titolare e dati per la fattura della struttura.
-- Dal vecchio gestionale (bb_tit_config_set, bb_alb_fiscali_salva): il titolare decide limiti di ricarica, menu, orario di ritiro,
-- termine di annullo e link delle recensioni; la struttura ha anche codice destinatario e PEC (colonne già presenti, mancava la scrittura).
-- Menu e tagli di ricarica: solo euro interi (la creazione dei QR confronta l'importo come numero intero).
-- Solo chiavi elencate e valori controllati: niente impostazione libera. I valori attuali non cambiano.
-- Nessuna parola di cancellazione.

create or replace function public.bb_impostazione_salva(p_chiave text, p_valore text) returns void
language plpgsql security definer set search_path = '' as $$
declare v text := btrim(coalesce(p_valore, '')); n numeric; x text; lista text[]; norm text[] := array[]::text[]; v_min numeric; v_max numeric; t time; v_tetto numeric;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_chiave in ('bb_ricarica_min', 'bb_ricarica_max') then
    begin n := replace(v, ',', '.')::numeric; exception when others then raise exception 'importo non valido'; end;
    if n <= 0 or n > 100000 then raise exception 'importo fuori limite'; end if;
    v := trim(trailing '.' from to_char(n, 'FM999990.99'));
    select coalesce((select valore::numeric from public.impostazioni where chiave = 'bb_ricarica_min'), 0) into v_min;
    select coalesce((select valore::numeric from public.impostazioni where chiave = 'bb_ricarica_max'), 100000) into v_max;
    if p_chiave = 'bb_ricarica_min' then v_min := n; else v_max := n; end if;
    if v_min > v_max then raise exception 'il minimo non può superare il massimo'; end if;
  elsif p_chiave in ('bb_ricarica_tagli', 'bb_offerte') then
    lista := string_to_array(replace(replace(v, ' ', ''), ';', ','), ',');
    if array_length(lista, 1) is null or array_length(lista, 1) > 8 then raise exception 'da 1 a 8 importi, separati da virgola'; end if;
    v_tetto := 10000; if p_chiave = 'bb_offerte' then v_tetto := 100; end if;
    foreach x in array lista loop
      if x = '' then continue; end if;
      if x !~ '^[0-9]{1,5}$' then raise exception 'importo non valido (solo euro interi): %', x; end if;
      n := x::numeric;
      if n <= 0 or n > v_tetto then raise exception 'importo fuori limite: %', x; end if;
      norm := array_append(norm, n::integer::text);
    end loop;
    if array_length(norm, 1) is null then raise exception 'scrivi almeno un importo'; end if;
    v := array_to_string(norm, ',');
  elsif p_chiave = 'bb_asporto_ritiro_entro' then
    begin t := v::time; exception when others then raise exception 'orario non valido (ore:minuti)'; end;
    if t < time '06:00' or t > time '23:30' then raise exception 'orario fuori limite (dalle 06:00 alle 23:30)'; end if;
    v := to_char(t, 'HH24:MI');
  elsif p_chiave = 'bb_asporto_annullo_ore' then
    if v !~ '^[0-9]{1,2}$' or v::integer > 48 then raise exception 'ore non valide (da 0 a 48)'; end if;
    v := v::integer::text;
  elsif p_chiave = 'bb_recensioni_link' then
    if v <> '' and (v !~ '^https://[^[:space:]]+$' or length(v) > 500) then raise exception 'il link deve iniziare con https://'; end if;
  else
    raise exception 'impostazione non modificabile da qui';
  end if;
  insert into public.impostazioni (chiave, valore) values (p_chiave, v)
  on conflict (chiave) do update set valore = excluded.valore;
end $$;

-- Dati per la fattura della struttura (non toccano gli altri campi dell'anagrafica).
create or replace function public.bb_struttura_fiscali(p_id uuid, p_codice_destinatario text, p_pec text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_cod text := upper(btrim(coalesce(p_codice_destinatario, ''))); v_pec text := lower(btrim(coalesce(p_pec, '')));
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_cod <> '' and v_cod !~ '^[A-Z0-9]{7}$' then raise exception 'il codice destinatario ha 7 caratteri'; end if;
  if v_pec <> '' and v_pec !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'indirizzo PEC non valido'; end if;
  update public.bb_strutture set codice_destinatario = nullif(v_cod, ''), pec = nullif(v_pec, '') where id = p_id;
  if not found then raise exception 'struttura inesistente'; end if;
end $$;
