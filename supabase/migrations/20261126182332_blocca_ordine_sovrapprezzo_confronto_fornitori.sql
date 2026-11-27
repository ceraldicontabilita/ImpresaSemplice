-- Blocca l'invio dell'ordine se l'articolo canonico ha un'offerta più conveniente
-- da un altro fornitore per una misura normalizzata comune.
CREATE OR REPLACE FUNCTION public.ordine_invia(p_soggetto uuid, p_canale text, p_nota text, p_testo text)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare
  v_id bigint;
  v_tot numeric;
  v_blocco record;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_canale not in ('whatsapp','email','telefono','altro') then raise exception 'canale non valido'; end if;
  if not exists (
    select 1 from public.ordini_carrello
    where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null
  ) then raise exception 'il carrello di questo fornitore è vuoto'; end if;

  select c.descrizione,
         cp.prodotto,
         cur.unita,
         cur.prezzo,
         low.prezzo_min,
         round(cur.prezzo - low.prezzo_min, 4) as differenza,
         round((cur.prezzo - low.prezzo_min) / low.prezzo_min * 100, 2) as percentuale
    into v_blocco
    from public.ordini_carrello c
    join public.confronto_prezzi_fornitori cp
      on cp.soggetto_id = c.soggetto_id and cp.chiave = c.articolo_chiave
    cross join lateral (
      values
        ('€/pezzo'::text, cp.prezzo_per_pezzo),
        ('€/kg'::text, cp.prezzo_per_kg),
        ('€/litro'::text, cp.prezzo_per_litro)
    ) as cur(unita, prezzo)
    cross join lateral (
      select min(other_price.prezzo) as prezzo_min
      from public.confronto_prezzi_fornitori other_product
      cross join lateral (
        values
          ('€/pezzo'::text, other_product.prezzo_per_pezzo),
          ('€/kg'::text, other_product.prezzo_per_kg),
          ('€/litro'::text, other_product.prezzo_per_litro)
      ) as other_price(unita, prezzo)
      where other_product.nome_nostro_id = cp.nome_nostro_id
        and other_product.soggetto_id <> cp.soggetto_id
        and other_price.unita = cur.unita
        and other_price.prezzo is not null
    ) low
   where c.soggetto_id = p_soggetto
     and c.ordine_id is null
     and c.rimossa_il is null
     and cp.nome_nostro_id is not null
     and cur.prezzo is not null
     and low.prezzo_min is not null
     and cur.prezzo > low.prezzo_min + 0.00005
   order by case cur.unita when '€/pezzo' then 1 when '€/kg' then 2 else 3 end
   limit 1;

  if found then
    raise exception 'Invio bloccato: % (% ) costa % %; è superiore di % (% %%) rispetto all''offerta più conveniente. Verifica il fornitore prima di inviare.',
      v_blocco.prodotto, v_blocco.descrizione, v_blocco.prezzo, v_blocco.unita,
      v_blocco.differenza, v_blocco.percentuale;
  end if;

  select sum(quantita * prezzo_unitario) into v_tot
  from public.ordini_carrello
  where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null and prezzo_unitario is not null;
  insert into public.ordini (soggetto_id, canale, nota, testo, totale_stimato, creato_da)
  values (p_soggetto, p_canale, nullif(btrim(coalesce(p_nota, '')), ''), p_testo, v_tot, auth.jwt()->>'email')
  returning id into v_id;
  insert into public.ordini_righe (ordine_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota)
  select v_id, articolo_chiave, descrizione, quantita, unita, prezzo_unitario, nota
  from public.ordini_carrello
  where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null
  order by id;
  update public.ordini_carrello set ordine_id = v_id
  where soggetto_id = p_soggetto and ordine_id is null and rimossa_il is null;
  return v_id;
end
$function$;
