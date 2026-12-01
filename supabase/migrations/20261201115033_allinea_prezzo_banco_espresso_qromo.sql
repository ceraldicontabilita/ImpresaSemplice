-- Qromo, export PDF Banco - Bar & Dolci del 01/12/2026, pagina 1.
do $$
declare
  fonte_sha constant text := 'e5b2cd68f119d5e90a80da2660fa5e1dd99689587a412590d71230195c6016b6';
  prezzo_pdf constant numeric := 1.30;
  riga_banco jsonb;
  associazione jsonb;
  scheda public.prodotti%rowtype;
begin
  lock table public.menu_importazioni_listini in share row exclusive mode;
  if exists (select 1 from public.menu_importazioni_listini
             where origine = 'Qromo' and impronta = fonte_sha) then
    return;
  end if;

  select r, esito into strict riga_banco, associazione
  from public.menu_importazioni_listini i
  cross join lateral jsonb_array_elements(i.righe) r
  cross join lateral jsonb_array_elements(i.esiti) esito
  where i.origine = 'Qromo' and i.impronta = '4d2a76b4f2e4f4746f86a839184b57ad'
    and r->>1 = 'BANCO - Bar & Dolci' and r->>2 = 'Caffetteria'
    and r->>3 = 'Espresso (Kimbo, Miscela Extreme)' and r->>5 = 'banco'
    and esito->'righe_qromo' @> jsonb_build_array(r->0);

  select * into strict scheda from public.prodotti
  where id = (associazione->>'prodotto')::bigint
  for update;

  if scheda.prezzo_banco is distinct from (riga_banco->>4)::numeric
     and scheda.prezzo_banco is distinct from prezzo_pdf then
    raise exception 'Il prezzo Banco dell’Espresso è stato modificato dopo il listino di origine';
  end if;

  if scheda.prezzo_banco is distinct from prezzo_pdf then
    update public.prodotti
    set prezzo_banco = prezzo_pdf, aggiornato_il = now()
    where id = scheda.id;

    insert into public.prodotti_prezzi_storico
      (prodotto_id, banco_prima, banco_dopo, tavolo_prima, tavolo_dopo, utente)
    values (scheda.id, scheda.prezzo_banco, prezzo_pdf,
            scheda.prezzo_tavolo, scheda.prezzo_tavolo, 'importazione Qromo');
  end if;

  insert into public.menu_importazioni_listini (origine, impronta, righe, esiti)
  values ('Qromo', fonte_sha,
    jsonb_build_array(jsonb_set(riga_banco, '{4}', to_jsonb(prezzo_pdf))),
    jsonb_build_array(jsonb_build_object(
      'prodotto', scheda.id, 'nome', scheda.nome, 'categoria', riga_banco->>2,
      'risultato', case when scheda.prezzo_banco = prezzo_pdf then 'confermato' else 'aggiornato' end,
      'criterio', 'PDF Qromo, Banco - Bar & Dolci, pagina 1',
      'banco', prezzo_pdf, 'qromo_banco', prezzo_pdf, 'prima_banco', scheda.prezzo_banco,
      'righe_qromo', jsonb_build_array(riga_banco->0)
    )));
end
$$;
