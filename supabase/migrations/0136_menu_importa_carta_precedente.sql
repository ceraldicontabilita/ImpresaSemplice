-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Importa il Menu dalla carta del vecchio sito (JSON pubblico https://impresasemplice.online/menu/api/menu/carta, letto con pg_net).
-- Applicata il 13/11/2026: tabella menu_foto_origine e funzione menu_importa_carta(id_risposta_pg_net).
-- Regole: prezzo unico della vecchia carta → «prezzo banco» (il tavolo resta da decidere); allergeni «da confermare»;
-- prodotti senza prezzo nascosti; un prodotto già presente per nome identico (ricette portate in Menu) viene completato, non duplicato.
-- Esito: 30 categorie, 402 prodotti nuovi, 109 completati, 390 foto da copiare (Edge Function ricette-immagini, azione menu_foto).
-- ATTENZIONE: l'ultima istruzione (net.http_get) scarica la carta dal vecchio sito: su un database ricostruito serve solo se si vuole rifare l'importazione.
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113060856) ──
-- Importa il Menu dalla carta del vecchio sito (JSON pubblico /menu/api/menu/carta, già letto da pg_net): categorie, prodotti, prezzo,
-- descrizione, allergeni e foto. Regole: il prezzo della vecchia carta è UNO solo → va in «prezzo banco», il tavolo resta da decidere;
-- gli allergeni arrivano come «da confermare» (non sono confermati da nessuno in questo sistema); i prodotti senza prezzo restano nascosti.
-- Un prodotto già presente per nome identico (le ricette portate in Menu) viene completato, non duplicato. Nulla viene cancellato.
create table if not exists public.menu_foto_origine (
  prodotto_id bigint primary key references public.prodotti(id),
  url text not null,
  importata_il timestamptz,
  errore text
);
alter table public.menu_foto_origine enable row level security;
create policy lettura_ammessi on public.menu_foto_origine for select to authenticated using ((select public.ammesso()));
revoke all on public.menu_foto_origine from anon;
revoke insert, update, delete, truncate on public.menu_foto_origine from authenticated;
grant select on public.menu_foto_origine to authenticated;

create or replace function public.menu_importa_carta(p_risposta bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare j jsonb; c record; i record; v_cat bigint; v_id bigint; v_prezzo numeric; v_all text[]; v_ord integer := 0;
        n_cat integer := 0; n_nuovi integer := 0; n_compl integer := 0; n_foto integer := 0; mappa jsonb := '{}'::jsonb; v_menuord jsonb := '{}'::jsonb;
        v_codici text[];
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select content::jsonb into strict j from net._http_response where id = p_risposta and status_code = 200;
  if jsonb_typeof(j->'items') <> 'array' then raise exception 'risposta senza prodotti'; end if;
  for c in select m.value m, m.ordinality o from jsonb_array_elements(j->'menus') with ordinality m loop
    v_menuord := v_menuord || jsonb_build_object(c.m->>'id', c.o);
  end loop;
  -- categorie: nome della sottocategoria della vecchia carta; ordine = menu, poi posizione
  for c in select k.value k, k.ordinality o from jsonb_array_elements(j->'cats') with ordinality k order by coalesce((v_menuord->>(k.value->>'m'))::int, 99), k.ordinality loop
    v_ord := v_ord + 1;
    select id into v_cat from public.menu_categorie where public.nome_norm(nome) = public.nome_norm(btrim(c.k->>'n')) limit 1;
    if v_cat is null then
      insert into public.menu_categorie (nome, ordine, nascosta) values (btrim(c.k->>'n'), v_ord, false) returning id into v_cat; n_cat := n_cat + 1;
    end if;
    mappa := mappa || jsonb_build_object(c.k->>'id', v_cat);
  end loop;
  for i in select x.value x from jsonb_array_elements(j->'items') x loop
    v_cat := (mappa->>(i.x->>'c'))::bigint;
    if v_cat is null or btrim(coalesce(i.x->>'n', '')) = '' then continue; end if;
    v_prezzo := case when (i.x->>'p') ~ '^[0-9]+$' and (i.x->>'p')::numeric > 0 then (i.x->>'p')::numeric / 100 end;
    v_all := coalesce((select array_agg(distinct case a when 'gluten' then 'glutine' when 'milk' then 'latte' when 'egg' then 'uova' when 'wot' then 'frutta_guscio'
                 when 'dioxide' then 'solfiti' when 'fish' then 'pesce' when 'sesame' then 'sesamo' when 'peanuts' then 'arachidi' when 'celery' then 'sedano'
                 when 'soia' then 'soia' when 'clams' then 'molluschi' when 'lupins' then 'lupini' when 'shellfish' then 'crostacei' when 'mustard' then 'senape' end)
               from jsonb_array_elements_text(coalesce(i.x->'a', '[]'::jsonb)) a), array[]::text[]);
    v_all := array_remove(v_all, null);
    -- completa un prodotto già presente per nome identico (non confermato, senza prezzo), altrimenti ne crea uno
    select p.id into v_id from public.prodotti p where p.origine = 'ricetta' and p.prezzo_banco is null and p.categoria_id is null
       and public.nome_norm(p.nome) = public.nome_norm(i.x->>'n') order by p.id limit 1;
    if v_id is not null then
      update public.prodotti set categoria_id = v_cat, prezzo_banco = v_prezzo, descrizione = coalesce(descrizione, nullif(btrim(i.x->>'d'), '')),
             visibilita = case when v_prezzo is not null then 'sempre' else visibilita end, asporto = coalesce((i.x->>'dlv')::int = 1, true)
       where id = v_id;
      n_compl := n_compl + 1;
    else
      insert into public.prodotti (nome, origine, categoria_id, descrizione, prezzo_banco, visibilita, sala, asporto, bb, allergeni, allergeni_confermati, allergeni_fonte)
      values (btrim(i.x->>'n'), 'diretto', v_cat, nullif(btrim(i.x->>'d'), ''), v_prezzo, case when v_prezzo is not null then 'sempre' else 'nascosto' end,
              true, coalesce((i.x->>'dlv')::int = 1, true), false, v_all, false, 'carta precedente: da confermare')
      returning id into v_id;
      n_nuovi := n_nuovi + 1;
    end if;
    if (i.x->>'pic') like '/menu/api/menu/foto/%' then
      insert into public.menu_foto_origine (prodotto_id, url) values (v_id, 'https://impresasemplice.online' || (i.x->>'pic')) on conflict (prodotto_id) do nothing; n_foto := n_foto + 1;
    end if;
  end loop;
  return jsonb_build_object('categorie_nuove', n_cat, 'prodotti_nuovi', n_nuovi, 'prodotti_completati', n_compl, 'foto_da_importare', n_foto);
end $$;
revoke all on function public.menu_importa_carta(bigint) from public, anon;
grant execute on function public.menu_importa_carta(bigint) to authenticated, service_role;
select net.http_get('https://impresasemplice.online/menu/api/menu/carta', timeout_milliseconds := 60000);
