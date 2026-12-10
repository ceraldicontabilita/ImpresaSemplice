-- Dizionario dei Lotti: spostare un prodotto-fornitore su un altro nome, o unire un nome in un altro.
-- Non ha il limite «dal 1° gennaio 2026» di lotti_associa: sposta solo ciò che è già associato.
create or replace function public.lotti_sposta_articolo(p_articolo uuid, p_nome_nostro uuid)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if not exists (select 1 from public.nomi_nostri where id = p_nome_nostro) then raise exception 'nome di destinazione non trovato'; end if;
  update public.articoli_fornitore
     set stato = 'associato', nome_nostro_id = p_nome_nostro, deciso_il = now(), deciso_da = auth.jwt()->>'email'
   where id = p_articolo and stato = 'associato';
  if not found then raise exception 'prodotto non associato: usa «Togli» e poi associalo dalla coda'; end if;
end $f$;

create or replace function public.lotti_unisci_nome(p_da uuid, p_a uuid)
returns jsonb language plpgsql security definer set search_path = '' as $f$
declare v_n integer; v_tolto boolean := false;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_da = p_a then raise exception 'scegli un nome diverso'; end if;
  if not exists (select 1 from public.nomi_nostri where id = p_a) then raise exception 'nome di destinazione non trovato'; end if;
  update public.articoli_fornitore
     set nome_nostro_id = p_a, deciso_il = now(), deciso_da = auth.jwt()->>'email'
   where nome_nostro_id = p_da and stato = 'associato';
  get diagnostics v_n = row_count;
  -- il vecchio nome si toglie solo se nessuna ricetta, scheda o scorta lo usa ancora
  begin
    delete from public.nomi_nostri where id = p_da;
    v_tolto := true;
  exception when foreign_key_violation then v_tolto := false;
  end;
  return jsonb_build_object('spostati', v_n, 'nome_tolto', v_tolto);
end $f$;

revoke all on function public.lotti_sposta_articolo(uuid, uuid), public.lotti_unisci_nome(uuid, uuid) from public, anon;
grant execute on function public.lotti_sposta_articolo(uuid, uuid), public.lotti_unisci_nome(uuid, uuid) to authenticated;
