-- L'importazione Qromo resta la base del Menu. Le ricette si aggiungono da Lotti.
CREATE OR REPLACE FUNCTION public.menu_seleziona_ricetta(p_ricetta uuid, p_visibile boolean)
RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_id bigint;
  v_prodotto public.prodotti%rowtype;
BEGIN
  IF NOT public.ammesso() THEN RAISE insufficient_privilege; END IF;
  IF p_visibile IS NULL THEN RAISE EXCEPTION 'Scegli se mostrare la ricetta nel Menu'; END IF;

  -- Stesso ordine dei blocchi del ponte ricetta–prodotto, anche per la deselezione.
  PERFORM 1 FROM public.ricette WHERE id = p_ricetta FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Ricetta non trovata'; END IF;
  IF p_visibile THEN
    v_id := public.menu_da_ricetta(p_ricetta);
  ELSE
    SELECT id INTO v_id FROM public.prodotti WHERE ricetta_id = p_ricetta;
    IF v_id IS NULL THEN RETURN NULL; END IF;
  END IF;

  SELECT * INTO STRICT v_prodotto FROM public.prodotti WHERE id = v_id FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.menu_importati_qromo() q WHERE q.prodotto_id = v_id) THEN
    RAISE EXCEPTION 'Questa voce si gestisce nel Menu Qromo';
  END IF;
  IF (v_prodotto.visibilita <> 'nascosto') = p_visibile THEN RETURN v_id; END IF;

  PERFORM public.menu_salva_prodotto(v_id, v_prodotto.aggiornato_il,
    jsonb_build_object('visibilita', CASE WHEN p_visibile THEN 'sempre' ELSE 'nascosto' END));
  RETURN v_id;
END;
$function$;
GRANT EXECUTE ON FUNCTION public.menu_seleziona_ricetta(uuid, boolean) TO authenticated;

-- Riallineamento iniziale. Si cambia solo la visibilità delle voci estranee
-- all'importazione risolta. Prezzi, schede, canali e collegamenti restano registrati.
WITH importati AS MATERIALIZED (
  SELECT DISTINCT (esito->>'prodotto')::bigint AS id
  FROM public.menu_importazioni_listini i
  CROSS JOIN LATERAL jsonb_array_elements(i.esiti) esito
  JOIN public.prodotti p ON p.id = (esito->>'prodotto')::bigint
  WHERE i.origine = 'Qromo'
)
UPDATE public.prodotti p
SET visibilita = 'nascosto', aggiornato_il = now()
WHERE p.visibilita <> 'nascosto'
  AND EXISTS (SELECT 1 FROM importati)
  AND NOT EXISTS (SELECT 1 FROM importati i WHERE i.id = p.id);
