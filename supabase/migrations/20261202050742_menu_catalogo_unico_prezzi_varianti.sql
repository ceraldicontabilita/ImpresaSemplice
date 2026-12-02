-- L'editor del catalogo usa lo stesso salvataggio dei prezzi di banco e sala delle altre aree.
CREATE OR REPLACE FUNCTION public.menu_salva_prodotto(p_id bigint, p_letto timestamp with time zone, p_campi jsonb)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_ora timestamptz := now();
  v_banco numeric;
  v_tavolo numeric;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.prodotti set
    nome = coalesce(nullif(btrim(p_campi->>'nome'), ''), nome),
    descrizione = case when p_campi ? 'descrizione' then nullif(btrim(p_campi->>'descrizione'), '') else descrizione end,
    categoria_id = case when p_campi ? 'categoria_id' then (p_campi->>'categoria_id')::bigint else categoria_id end,
    visibilita = coalesce(p_campi->>'visibilita', visibilita),
    dalle = case when p_campi ? 'dalle' then (p_campi->>'dalle')::time else dalle end,
    alle = case when p_campi ? 'alle' then (p_campi->>'alle')::time else alle end,
    sala = coalesce((p_campi->>'sala')::boolean, sala),
    asporto = coalesce((p_campi->>'asporto')::boolean, asporto),
    bb = coalesce((p_campi->>'bb')::boolean, bb),
    allergeni = case when p_campi ? 'allergeni' then array(select jsonb_array_elements_text(p_campi->'allergeni')) else allergeni end,
    allergeni_confermati = case when p_campi ? 'allergeni' then true else allergeni_confermati end,
    allergeni_fonte = case when p_campi ? 'allergeni' then coalesce(p_campi->>'allergeni_fonte', 'confermati dal titolare') else allergeni_fonte end,
    aggiornato_il = v_ora
  where id = p_id and aggiornato_il = p_letto
  RETURNING prezzo_banco, prezzo_tavolo INTO v_banco, v_tavolo;
  if not found then raise exception 'il prodotto è cambiato nel frattempo: ricarica e riprova'; end if;
  IF p_campi ? 'prezzo_banco' OR p_campi ? 'prezzo_tavolo' THEN
    PERFORM public.prodotto_prezzi_salva(p_id,
      CASE WHEN p_campi ? 'prezzo_banco' THEN (p_campi->>'prezzo_banco')::numeric ELSE v_banco END,
      CASE WHEN p_campi ? 'prezzo_tavolo' THEN (p_campi->>'prezzo_tavolo')::numeric ELSE v_tavolo END);
  END IF;
  RETURN v_ora;
end $function$;

-- Due sfogliatelle mignon coincidono per denominazione e ingredienti riscontrati.
-- Si conserva il prodotto Qromo, con il suo storico, e si collega la ricetta.
DO $riordino$
DECLARE
  vo text;
  fonte text;
  v_ricetta uuid;
  prodotto_q public.prodotti%rowtype;
  prodotto_r public.prodotti%rowtype;
BEGIN
  FOR vo, fonte IN VALUES
    ('sfogliatella frolla mignon', 'ricotta di bufala, frutta candita, gocce di cioccolato'),
    ('sfogliatella riccia mignon', 'Pasta frolla - tuorlo d''uovo, Pasta frolla - sale')
  LOOP
    SELECT id INTO v_ricetta FROM public.ricette r
    WHERE public.nome_norm(r.web_dati#>>'{ricettario_unico,nome}')=public.nome_norm(vo)
      AND r.web_dati#>>'{ricettario_unico,ruolo}'='vendibile' AND NOT r.nascosta AND NOT r.semilavorato
    FOR UPDATE;
    IF NOT FOUND THEN CONTINUE; END IF;

    SELECT p.* INTO prodotto_q
    FROM public.prodotti p JOIN public.menu_categorie c ON c.id=p.categoria_id
    WHERE public.nome_norm(p.nome)=public.nome_norm(vo)
      AND c.nome='Dolci' AND p.ricetta_id IS NULL AND p.visibilita='nascosto'
      AND NOT p.allergeni_confermati AND strpos(p.descrizione, fonte)>0
      AND EXISTS (
        SELECT 1 FROM public.menu_importazioni_listini i
        CROSS JOIN LATERAL jsonb_array_elements(i.esiti) e
        WHERE i.origine='Qromo' AND e->>'prodotto'=p.id::text
      )
    FOR UPDATE OF p;
    IF NOT FOUND THEN CONTINUE; END IF;

    SELECT p.* INTO prodotto_r
    FROM public.prodotti p WHERE p.ricetta_id=v_ricetta
      AND p.visibilita='nascosto' AND p.prezzo_banco IS NULL AND p.prezzo_tavolo IS NULL
      AND NOT p.allergeni_confermati AND p.tracce IS NULL
      AND p.allergeni IS NOT DISTINCT FROM prodotto_q.allergeni
      AND NOT EXISTS (SELECT 1 FROM public.banco_consumi s WHERE s.prodotto_id=p.id)
      AND NOT EXISTS (SELECT 1 FROM public.menu_ordini_righe s WHERE s.prodotto_id=p.id)
      AND NOT EXISTS (SELECT 1 FROM public.bb_asporto_righe s WHERE s.prodotto_id=p.id)
      AND NOT EXISTS (SELECT 1 FROM public.bb_offerte_prodotti s WHERE s.prodotto_id=p.id)
      AND NOT EXISTS (SELECT 1 FROM public.bb_voucher s WHERE p.id IN (s.bevanda_id,s.principale_id))
      AND NOT EXISTS (SELECT 1 FROM public.prodotti_nome_nostro s WHERE s.prodotto_id=p.id)
      AND NOT EXISTS (SELECT 1 FROM public.menu_foto_origine s WHERE s.prodotto_id=p.id)
      AND NOT EXISTS (SELECT 1 FROM public.prodotti_prezzi_storico s WHERE s.prodotto_id=p.id)
    FOR UPDATE OF p;
    IF NOT FOUND THEN CONTINUE; END IF;

    UPDATE public.prodotti SET ricetta_id=NULL, origine='diretto', aggiornato_il=now()
    WHERE id=prodotto_r.id;
    UPDATE public.prodotti SET ricetta_id=prodotto_r.ricetta_id, origine='ricetta', aggiornato_il=now()
    WHERE id=prodotto_q.id;
  END LOOP;
END;
$riordino$;
