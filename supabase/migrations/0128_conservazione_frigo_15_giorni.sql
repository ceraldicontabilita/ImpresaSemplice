-- Regola del titolare (vecchio AGENT_RULES, «Scadenze dei prodotti»): in frigorifero la produzione non supera 15 giorni di giacenza; tetto di 3 mesi per ogni prodotto.
create or replace function public.conservazione_salva(p_nome uuid, p_modalita text, p_giorni integer) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_modalita = 'frigo' and p_giorni > 15 then raise exception 'in frigorifero la produzione non supera 15 giorni di giacenza (regola del titolare)'; end if;
  if p_giorni > 90 then raise exception 'la durata massima è di 3 mesi (90 giorni)'; end if;
  insert into public.conservazione_durate (nome_nostro_id, modalita, giorni, fonte, grado, aggiornata_il)
  values (p_nome, p_modalita, p_giorni, coalesce(auth.jwt()->>'email', 'titolare'), 'deciso', now())
  on conflict (nome_nostro_id, modalita) do update set giorni = excluded.giorni, fonte = excluded.fonte, aggiornata_il = now();
end $$;
revoke all on function public.conservazione_salva(uuid, text, integer) from public, anon;
grant execute on function public.conservazione_salva(uuid, text, integer) to authenticated;
