-- Usa i fattori verificati per articolo, fornitore e unità della fattura.
CREATE OR REPLACE FUNCTION public.lotto_base_documentata(descr text, unita text, famiglia text, conversione jsonb)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT CASE WHEN (conversione ->> famiglia)::numeric > 0
    THEN jsonb_build_object('famiglia', famiglia, 'base', (conversione ->> famiglia)::numeric)
    ELSE public.lotto_base(descr, unita, famiglia) END
$$;

SET LOCAL search_path = public, pg_catalog;
CREATE OR REPLACE VIEW public.magazzino_lotti WITH (security_invoker=true) AS
 SELECT fr.id AS riga_id,
    f.id AS fattura_id,
    f.numero,
    f.data AS data_fattura,
    s.id AS soggetto_id,
    s.denominazione AS fornitore,
    btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione,
    nn.id AS nome_nostro_id,
    nn.nome AS nome_nostro,
    lotti_codice_fornitore(fr.descrizione) AS lotto_fornitore,
    (((f.numero || ' · '::text) || to_char(f.data::timestamp with time zone, 'DD/MM/YYYY'::text)) || ' · '::text) || s.denominazione AS lotto,
    fr.quantita AS carico,
    e.u AS unita,
    COALESCE(m.scaricato, 0::numeric) AS scaricato,
    fr.quantita - COALESCE(m.scaricato, 0::numeric) AS giacenza,
    (public.lotto_base_documentata(fr.descrizione, e.u, 'pezzi', CASE WHEN af.stato_conversione = 'documentata' AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita)) END) ->> 'base'::text)::numeric AS pezzi_per_unita,
    (fr.quantita - COALESCE(m.scaricato, 0::numeric)) * ((public.lotto_base_documentata(fr.descrizione, e.u, 'pezzi', CASE WHEN af.stato_conversione = 'documentata' AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita)) END) ->> 'base'::text)::numeric) AS pezzi_giacenza,
    CASE WHEN af.stato_conversione = 'documentata' AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita)) END AS conversione_documentata
   FROM fatture_righe fr
     CROSS JOIN LATERAL ( SELECT unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) AS u) e
     JOIN fatture f ON f.id = fr.fattura_id
     JOIN soggetti s ON s.id = f.soggetto_id
     JOIN lotti_fornitori lf ON lf.soggetto_id = f.soggetto_id AND lf.stato = 'merce'::text
     LEFT JOIN fornitori_anagrafica fa ON fa.soggetto_id = f.soggetto_id
     LEFT JOIN articoli_fornitore af ON af.soggetto_id = f.soggetto_id AND af.chiave = lotti_chiave(fr.descrizione)
     LEFT JOIN nomi_nostri nn ON nn.id = af.nome_nostro_id
     LEFT JOIN ( SELECT magazzino_movimenti.riga_id,
            sum(
                CASE
                    WHEN magazzino_movimenti.tipo = 'storno'::text THEN - magazzino_movimenti.quantita
                    ELSE magazzino_movimenti.quantita
                END) AS scaricato
           FROM magazzino_movimenti
          GROUP BY magazzino_movimenti.riga_id) m ON m.riga_id = fr.id
  WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-09-01'::date AND NOT COALESCE(f.nota_credito, false) AND COALESCE(fr.prezzo_totale, 0::numeric) <> 0::numeric AND COALESCE(fr.quantita, 0::numeric) > 0::numeric AND COALESCE(af.stato, 'da_associare'::text) <> 'escluso'::text AND COALESCE(fa.escluso_magazzino, false) = false;

CREATE OR REPLACE FUNCTION public.magazzino_scarica_base(p_nome uuid, p_base numeric, p_famiglia text, p_origine text, p_chiave uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_nome text; v_limite date; v_oggi date := (now() at time zone 'Europe/Rome')::date; v_disp numeric; v_resto numeric := p_base; l record; f numeric; v_prendo numeric; v_mov jsonb := '[]'::jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_base is null or p_base <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  if btrim(coalesce(p_origine, '')) = '' then raise exception 'indica l''origine dello scarico'; end if;
  if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
  if exists (select 1 from public.magazzino_movimenti where chiave = p_chiave and tipo = 'scarico') then return jsonb_build_object('esito', 'gia_scaricato'); end if;
  select nome into v_nome from public.nomi_nostri where id = p_nome;
  if v_nome is null then raise exception 'nome nostro inesistente'; end if;
  perform pg_advisory_xact_lock(hashtext('magazzino_' || p_nome::text));
  v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
  select coalesce(sum(x.giacenza * (x.fatt->>'base')::numeric), 0) into v_disp from (
    select giacenza, public.lotto_base_documentata(descrizione, unita, p_famiglia, conversione_documentata) as fatt from public.magazzino_lotti
     where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite) x where x.fatt->>'famiglia' = p_famiglia;
  if v_disp < p_base then return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_disp, 'richiesta', p_base); end if;
  for l in select riga_id, giacenza, unita, public.lotto_base_documentata(descrizione, unita, p_famiglia, conversione_documentata) as fatt from public.magazzino_lotti
            where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite order by data_fattura, riga_id loop
    exit when v_resto < 0.5;
    if l.fatt is null or l.fatt->>'famiglia' <> p_famiglia then continue; end if;
    f := (l.fatt->>'base')::numeric;
    v_prendo := least(l.giacenza, greatest(0.001, round(v_resto / f, 3)));
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore)
    values (l.riga_id, 'scarico', v_prendo, l.unita, 'fifo', btrim(p_origine), p_chiave, coalesce(auth.jwt()->>'email', 'sistema'));
    v_resto := v_resto - v_prendo * f;
    v_mov := v_mov || jsonb_build_object('riga_id', l.riga_id, 'quantita', v_prendo, 'unita', l.unita);
  end loop;
  return jsonb_build_object('esito', 'scaricato', 'movimenti', v_mov);
end $function$;

CREATE OR REPLACE FUNCTION public.magazzino_scarica_interna(p_nome uuid, p_base numeric, p_famiglia text, p_origine text, p_chiave uuid, p_operatore text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_nome text; v_limite date; v_oggi date := (now() at time zone 'Europe/Rome')::date; v_disp numeric; v_resto numeric := p_base; l record; f numeric; v_prendo numeric;
begin
  if p_base is null or p_base <= 0 then raise exception 'la quantità deve essere positiva'; end if;
  if exists (select 1 from public.magazzino_movimenti where chiave = p_chiave and tipo = 'scarico') then return jsonb_build_object('esito', 'gia_scaricato'); end if;
  select nome into v_nome from public.nomi_nostri where id = p_nome;
  if v_nome is null then raise exception 'nome nostro inesistente'; end if;
  perform pg_advisory_xact_lock(hashtext('magazzino_' || p_nome::text));
  v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
  select coalesce(sum(x.giacenza * (x.fatt->>'base')::numeric), 0) into v_disp from (
    select giacenza, public.lotto_base_documentata(descrizione, unita, p_famiglia, conversione_documentata) as fatt from public.magazzino_lotti where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite) x where x.fatt->>'famiglia' = p_famiglia;
  if v_disp < p_base then return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_disp, 'richiesta', p_base); end if;
  for l in select riga_id, giacenza, unita, public.lotto_base_documentata(descrizione, unita, p_famiglia, conversione_documentata) as fatt from public.magazzino_lotti
            where nome_nostro_id = p_nome and giacenza > 0 and data_fattura >= v_limite order by data_fattura, riga_id loop
    exit when v_resto < 0.5;
    if l.fatt is null or l.fatt->>'famiglia' <> p_famiglia then continue; end if;
    f := (l.fatt->>'base')::numeric;
    v_prendo := least(l.giacenza, greatest(0.001, round(v_resto / f, 3)));
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore) values (l.riga_id, 'scarico', v_prendo, l.unita, 'fifo', btrim(p_origine), p_chiave, p_operatore);
    v_resto := v_resto - v_prendo * f;
  end loop;
  return jsonb_build_object('esito', 'scaricato');
end $function$;

CREATE OR REPLACE FUNCTION public.produzione_righe(p_ricetta uuid, p_dosi numeric, p_modalita text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare i record; v_out jsonb := '[]'::jsonb; v_fam text; v_fatt numeric; v_q numeric; v_disp numeric; v_esito text; v_giorni integer; v_nome text;
        v_oggi date := (now() at time zone 'Europe/Rome')::date; v_limite date;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for i in select * from public.ricette_ingredienti where ricetta_id = p_ricetta order by ordine, id loop
    v_fam := public.unita_famiglia(i.unita); v_fatt := public.unita_fattore(i.unita); v_q := null; v_disp := null; v_giorni := null; v_nome := null;
    if i.nome_nostro_id is not null then
      select nome into v_nome from public.nomi_nostri where id = i.nome_nostro_id;
      select giorni into v_giorni from public.conservazione_durate where nome_nostro_id = i.nome_nostro_id and modalita = p_modalita;
    end if;
    if (i.nome_nostro_id is not null and exists (select 1 from public.nomi_nostri nn where nn.id = i.nome_nostro_id and nn.illimitato)) or i.nome_nostro_id is null and i.testo ~* '^\s*(acqua(\s+(tiepida|fredda|calda|bollente|fresca|del rubinetto|di rubinetto|q\.?b\.?))*|ghiaccio)\s*$' then v_esito := 'saltato';
    elsif i.quantita is null then v_esito := 'senza_quantita';
    elsif i.unita is null or btrim(i.unita) = '' then v_esito := 'nessuna_unita';
    elsif v_fam is null then v_esito := 'non_convertibile';
    elsif i.nome_nostro_id is null then v_esito := 'senza_nome'; v_q := round(i.quantita * v_fatt * p_dosi, 3);
    else
      v_q := round(i.quantita * v_fatt * p_dosi, 3);
      v_limite := case when v_nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then (v_oggi - interval '1 month')::date else (v_oggi - interval '3 months')::date end;
      select coalesce(sum(l.giacenza * (public.lotto_base_documentata(l.descrizione, l.unita, v_fam, l.conversione_documentata)->>'base')::numeric), 0) into v_disp from public.magazzino_lotti l
       where l.nome_nostro_id = i.nome_nostro_id and public.lotto_base_documentata(l.descrizione, l.unita, v_fam, l.conversione_documentata) is not null and l.giacenza > 0 and l.data_fattura >= v_limite;
      v_esito := case when v_disp >= v_q then 'scaricato' else 'insufficiente' end;
    end if;
    v_out := v_out || jsonb_build_object('ingrediente_id', i.id, 'testo', i.testo, 'nome_nostro_id', i.nome_nostro_id, 'nome_nostro', v_nome,
      'richiesto_base', v_q, 'famiglia', v_fam, 'disponibile_base', v_disp, 'esito', v_esito, 'giorni', v_giorni);
  end loop;
  return v_out;
end $function$;

CREATE OR REPLACE FUNCTION public.scorta_controlla(p_nome uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.scorte_minime; giac numeric;
begin
  select * into s from public.scorte_minime where nome_nostro_id = p_nome and attiva;
  if not found or s.soggetto_id is null or s.articolo_chiave is null then return; end if;
  select coalesce(sum(l.giacenza * (public.lotto_base_documentata(l.descrizione, l.unita, s.famiglia, l.conversione_documentata)->>'base')::numeric), 0) into giac from public.magazzino_lotti l
   where l.nome_nostro_id = p_nome and l.giacenza > 0 and public.lotto_base_documentata(l.descrizione, l.unita, s.famiglia, l.conversione_documentata) is not null;
  if giac >= s.minima then return; end if;
  if exists (select 1 from public.ordini_carrello where ordine_id is null and rimossa_il is null and (da_scorta = p_nome or (soggetto_id = s.soggetto_id and articolo_chiave = s.articolo_chiave))) then return; end if;
  insert into public.ordini_carrello (soggetto_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota, aggiunto_da, automatica, da_scorta)
  select s.soggetto_id, s.articolo_chiave, p.descrizione, s.ordine_quantita, coalesce(s.ordine_unita, p.unita), p.prezzo_unitario, 'Sotto scorta minima', 'sistema', true, p_nome
  from public.ordini_prezzi_ultimi p where p.soggetto_id = s.soggetto_id and p.chiave = s.articolo_chiave;
end $function$;
