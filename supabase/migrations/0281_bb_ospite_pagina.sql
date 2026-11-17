-- 0281 · B&B: pagina pubblica dell'ospite (ospite.html?c=<codice>).
-- Dal vecchio gestionale (bb_ospite / bb_qr_ospite_json / recensioni): l'ospite apre il link del suo buono, senza account,
-- vede il QR da mostrare al banco, cosa ha scelto, gli allergeni dei prodotti (solo se confermati) e, a colazione fatta, il link alle recensioni.
-- Il codice del buono (14 caratteri casuali) è l'unica chiave. Non si mostra mai il prezzo né il credito dell'albergo.
-- Il link delle recensioni è una impostazione del titolare (bb_recensioni_link): finché è vuoto, non si mostra niente.
-- Nessuna parola di cancellazione.

create or replace function public.bb_ospite_apri(p_codice text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v public.bb_voucher%rowtype; v_cod text := upper(btrim(regexp_replace(coalesce(p_codice, ''), '^BBQ:', '', 'i')));
begin
  if v_cod !~ '^[A-Z0-9]{8,20}$' then return jsonb_build_object('esito', 'non_trovato'); end if;
  select * into v from public.bb_voucher where codice = v_cod;
  if not found then return jsonb_build_object('esito', 'non_trovato'); end if;
  return jsonb_build_object(
    'esito', 'ok',
    'codice', v.codice,
    'stato', v.stato,
    'struttura', (select s.nome from public.bb_strutture s where s.id = v.struttura_id),
    'camera', v.camera,
    'scelta', v.scelta,
    'usato_il', v.usato_il,
    'prodotti', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome,
        'allergeni_confermati', p.allergeni_confermati,
        'allergeni', case when p.allergeni_confermati then to_jsonb(coalesce(p.allergeni, array[]::text[])) else null end,
        'tracce', case when p.allergeni_confermati then to_jsonb(coalesce(p.tracce, array[]::text[])) else null end) order by p.nome)
      from public.prodotti p where p.id in (v.principale_id, v.bevanda_id)), '[]'::jsonb),
    'allergeni_nomi', coalesce((select jsonb_agg(jsonb_build_object('codice', a.codice, 'nome', a.nome) order by a.ordine) from public.allergeni a), '[]'::jsonb),
    'recensioni_link', case when v.stato = 'usato' then nullif((select i.valore from public.impostazioni i where i.chiave = 'bb_recensioni_link'), '') end);
end $$;
