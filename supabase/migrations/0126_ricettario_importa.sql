-- Importazione del Ricettario del titolare (artefatto «Ricettario – ricette e ingredienti», salvataggio del 11/11/2026) nelle ricette del nuovo sistema.
--  • Solo aggiunte: una ricetta già presente (stesso id) non si tocca; gli ingredienti si scrivono solo se la ricetta non ne ha.
--  • Il nome normalizzato scritto nel Ricettario resta una PROPOSTA (nome_proposto): non diventa mai un nome nostro per somiglianza.
--    Fanno eccezione i «nomi nuovi» creati dal titolare nel Ricettario: diventano nomi nostri e si collegano agli ingredienti che li usano.
--  • Le ricette segnate «elimina» dal titolare si importano nascoste (la cancellazione resta una sua decisione). Le associazioni fornitore → nome nostro
--    salvate nel Ricettario NON si applicano qui: vanno riviste in Lotti › Fornitori e dizionario.
alter table public.ricette_ingredienti add column if not exists nome_proposto text;

create or replace function public.ricettario_importa(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare r jsonb; i jsonb; n text; v_nuove integer := 0; v_ing integer := 0; v_nomi integer := 0; v_id uuid; v_nn uuid; v_base uuid; b jsonb;
begin
  for n in select jsonb_array_elements_text(p->'nomi_nuovi') loop
    insert into public.nomi_nostri (nome, creato_da) values (btrim(n), 'Ricettario del titolare (11/11/2026)') on conflict (lower(btrim(nome))) do nothing;
    if found then v_nomi := v_nomi + 1; end if;
  end loop;
  for r in select jsonb_array_elements(p->'ricette') loop
    v_id := (r->>'id')::uuid;
    insert into public.ricette (id, nome, dosi_base, porzioni, peso_pezzo_g, bagna_pezzo_g, extra_per, semilavorato, nascosta, fonte)
    values (v_id, r->>'nome', coalesce((r->>'dosi_base')::numeric, 1), (r->>'porzioni')::integer, (r->>'peso_pezzo_g')::numeric, (r->>'bagna_pezzo_g')::numeric,
            r->>'extra_per', (r->>'semilavorato')::boolean, (r->>'nascosta')::boolean, r->>'fonte')
    on conflict (id) do nothing;
    if found then v_nuove := v_nuove + 1; end if;
    if not exists (select 1 from public.ricette_ingredienti where ricetta_id = v_id) then
      for i in select jsonb_array_elements(r->'ing') loop
        v_nn := null;
        if i ? 'nn' then select id into v_nn from public.nomi_nostri where lower(btrim(nome)) = lower(btrim(i->>'nn')); end if;
        insert into public.ricette_ingredienti (ricetta_id, ordine, testo, nome_nostro_id, quantita, unita, nome_proposto)
        values (v_id, (i->>'o')::integer, i->>'t', v_nn, (i->>'q')::numeric, i->>'u', i->>'p');
        v_ing := v_ing + 1;
      end loop;
    end if;
  end loop;
  -- secondo passo: ricette base e sub-ricette (per nome)
  for r in select jsonb_array_elements(p->'ricette') loop
    v_id := (r->>'id')::uuid;
    if nullif(r->>'base_nome', '') is not null then
      select id into v_base from public.ricette where lower(btrim(nome)) = lower(btrim(r->>'base_nome')) and id <> v_id order by (fonte like 'ricettario%') desc limit 1;
      if v_base is not null then update public.ricette set base_id = v_base where id = v_id and base_id is null; end if;
    end if;
    for b in select jsonb_array_elements(r->'basi') loop
      select id into v_base from public.ricette where lower(btrim(nome)) = lower(btrim(b->>'nome')) and id <> v_id limit 1;
      if v_base is not null then
        insert into public.ricette_basi (ricetta_id, base_id, quantita, unita) values (v_id, v_base, (b->>'q')::numeric, b->>'u') on conflict do nothing;
      end if;
    end loop;
  end loop;
  return jsonb_build_object('ricette_nuove', v_nuove, 'ingredienti', v_ing, 'nomi_nostri_nuovi', v_nomi);
end $$;
revoke all on function public.ricettario_importa(jsonb) from public, anon, authenticated;
