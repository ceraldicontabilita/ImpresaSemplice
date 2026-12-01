-- Collega le ricette vendibili alle schede esistenti, preservando il listino e la carta.
do $$
declare
  voce record;
  categoria_dolci bigint;
  prodotto_trovato bigint;
begin
  lock table public.prodotti in share row exclusive mode;

  select id into strict categoria_dolci
  from public.menu_categorie
  where nome = 'Dolci';

  for voce in
    select m.nome_prodotto, r.id as ricetta_id,
           public.nome_da_menu(r.web_dati #>> '{ricettario_unico,nome}') as nuovo_nome
    from (values
      ('c6c6895e-0ae1-5de5-8888-f233821c3500'::uuid, 'Babà Panna e Cioccolato'),
      ('80fc9ef4-3fdc-56de-97bd-c58194132687', 'Babà panna e Fragoline'),
      ('f2b2dcae-4f6f-58b6-9b58-761edd111f32', 'Babà Panna e Pistacchio'),
      ('16639bb6-6fd0-5ba6-995f-774f8cf26c7d', 'BabàMisù'),
      ('64681317-d676-5b97-a912-f97087e36f41', 'Biscotto Pasta Frolla al Cioccolato'),
      ('4fbb3475-0aa5-58f8-9546-40e4bc6dffb8', null),
      ('5d91eb5b-4c99-5e28-b764-cd1a2ebe7e3a', 'Brioche Classica Mignon'),
      ('e276ba17-5bd6-5232-a335-8ab7f40d9100', 'Via Col Vento')
    ) as m(ricetta_id, nome_prodotto)
    join public.ricette r on r.id = m.ricetta_id
    where not r.nascosta and not r.semilavorato
      and r.web_dati #>> '{ricettario_unico,ruolo}' = 'vendibile'
      and r.web_dati #>> '{ricettario_unico,consultazione}' is distinct from 'true'
      and not exists (select 1 from public.prodotti p where p.ricetta_id = r.id)
  loop
    begin
      select id into strict prodotto_trovato
      from public.prodotti
      where nome = coalesce(voce.nome_prodotto, voce.nuovo_nome)
        and categoria_id = categoria_dolci;
    exception when no_data_found then
      if voce.nome_prodotto is not null then
        raise exception 'Scheda Menu da collegare non trovata: %', voce.nome_prodotto;
      end if;
      insert into public.prodotti (nome, origine, ricetta_id, categoria_id)
      values (voce.nuovo_nome, 'ricetta', voce.ricetta_id, categoria_dolci);
      continue;
    end;

    update public.prodotti
    set origine = 'ricetta', ricetta_id = voce.ricetta_id, aggiornato_il = now()
    where id = prodotto_trovato and ricetta_id is null;
    if not found then
      raise exception 'La scheda Menu % ha già una ricetta', prodotto_trovato;
    end if;
  end loop;
end
$$;
