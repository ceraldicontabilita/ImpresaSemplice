-- Carta pubblica del Menu (per i clienti, senza accesso). Regole del vecchio gestionale:
--  • visibilità decisa dal titolare: «sempre», «dalle ore alle ore» (fuso Europe/Rome, fasce notturne ammesse, estremo finale escluso), «esaurito» e «nascosto» non si mostrano;
--    una categoria nascosta, o fuori dal suo orario, nasconde i suoi prodotti; «di stagione» non è ancora definita e NON si pubblica (da chiedere al titolare);
--  • due prezzi distinti, banco e tavolo: si mostra quello deciso, mai l'uno al posto dell'altro; senza alcun prezzo il prodotto non si pubblica;
--  • allergeni: si mostrano solo se confermati dal titolare; un dato non confermato è «da confermare», mai «nessun allergene»;
--  • le preparazioni interne non sono nel Menu (non hanno un prodotto). Nessun dato personale.
create or replace function public.carta_pubblica(p_ora time default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_ora time := coalesce(p_ora, (now() at time zone 'Europe/Rome')::time);
begin
  return jsonb_build_object(
    'aggiornata', now(),
    'allergeni', coalesce((select jsonb_agg(jsonb_build_object('codice', codice, 'nome', nome) order by ordine) from public.allergeni), '[]'::jsonb),
    'categorie', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'prodotti', pr.lista) order by c.ordine, c.nome)
      from public.menu_categorie c
      join lateral (
        select jsonb_agg(jsonb_build_object(
            'id', p.id, 'nome', p.nome, 'descrizione', p.descrizione, 'prezzo_banco', p.prezzo_banco, 'prezzo_tavolo', p.prezzo_tavolo,
            'foto', p.foto_url,
            'allergeni', case when p.allergeni_confermati then to_jsonb(coalesce(p.allergeni, array[]::text[])) else null end,
            'tracce', case when p.allergeni_confermati then to_jsonb(coalesce(p.tracce, array[]::text[])) else null end,
            'allergeni_confermati', p.allergeni_confermati) order by p.nome) as lista
        from public.prodotti p
        where p.categoria_id = c.id and (p.prezzo_banco is not null or p.prezzo_tavolo is not null)
          and (p.visibilita = 'sempre'
               or (p.visibilita = 'orario' and p.dalle is not null and p.alle is not null
                   and case when p.dalle <= p.alle then v_ora >= p.dalle and v_ora < p.alle else v_ora >= p.dalle or v_ora < p.alle end))
      ) pr on pr.lista is not null
      where not c.nascosta
        and (c.dalle is null or c.alle is null
             or case when c.dalle <= c.alle then v_ora >= c.dalle and v_ora < c.alle else v_ora >= c.dalle or v_ora < c.alle end)
    ), '[]'::jsonb));
end $$;
revoke all on function public.carta_pubblica(time) from public;
grant execute on function public.carta_pubblica(time) to anon, authenticated;
