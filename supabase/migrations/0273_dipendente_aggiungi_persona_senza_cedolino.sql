-- 0273: aggiungere a mano una persona che non ha cedolini (non è in HR) e darle il PIN per il tablet, 17/11/2026.
-- Richiesta del titolare: la pagina «Dipendenti e PIN» mostra solo chi è nato dai cedolini (origine «cedolini»); serve poter
-- generare il PIN anche per persone che non lavorano come dipendenti (aiuto, familiare, socio, collaboratore). Il PIN si genera
-- con la funzione già esistente dipendente_pin_genera. La persona nasce attiva, con origine «manuale»: nessun cedolino la riattiva
-- o la disattiva (oggi nessuna funzione cambia «attivo» da sola).
-- Solo create function. Nessuna parola di cancellazione.

create or replace function public.dipendente_aggiungi(p_nominativo text, p_codice_fiscale text default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_nome text := upper(btrim(regexp_replace(coalesce(p_nominativo, ''), '\s+', ' ', 'g')));
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if length(v_nome) < 3 then raise exception 'scrivi nome e cognome'; end if;
  if exists (select 1 from public.dipendenti where upper(nominativo) = v_nome) then raise exception 'esiste già una persona con questo nome'; end if;
  insert into public.dipendenti (nominativo, codice_fiscale, attivo, origine)
  values (v_nome, nullif(upper(btrim(p_codice_fiscale)), ''), true, 'manuale') returning id into v_id;
  return v_id;
end $$;
revoke all on function public.dipendente_aggiungi(text, text) from public, anon;
grant execute on function public.dipendente_aggiungi(text, text) to authenticated;
