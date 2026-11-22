-- 0598: Provvisori, pagamento diviso cassa + banca (voce 6, «Conferma divisione» del vecchio gestionale)
-- Una parte si paga in contanti (riga in Prima nota cassa, come la conferma in cassa: data, motivo se non è oggi),
-- il resto resta «in attesa della banca» con una nota che dice quanto manca. Il resto si lega poi al movimento di banca come ogni altro pagamento.
create or replace function public.provvisorio_conferma_divisione(p_fattura uuid, p_data date, p_importo_cassa numeric, p_motivo text default null)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare v_resta numeric; v_id bigint;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select round(c.dovuto - c.collegato - c.dichiarato, 2) into v_resta from public.fatture_pagamento_controllo c where c.id = p_fattura;
  if v_resta is null then raise exception 'Fattura non trovata'; end if;
  if p_importo_cassa is null or p_importo_cassa <= 0 then raise exception 'Importo in cassa non valido'; end if;
  if p_importo_cassa >= v_resta - 0.005 then
    raise exception 'La parte in cassa deve essere minore di quanto resta (% €): per pagare tutto in cassa usa «Pagata in cassa»', replace(v_resta::text, '.', ',');
  end if;
  v_id := public.provvisorio_conferma_cassa(p_fattura, p_data, p_importo_cassa, p_motivo);
  update public.prima_nota set nota = nota || ' · parte di una divisione cassa + banca' where id = v_id;
  insert into public.provvisori_decisioni (fattura_id, esito, nota)
  values (p_fattura, 'attesa_banca', 'Divisione: ' || replace(round(p_importo_cassa, 2)::text, '.', ',') || ' € pagati in cassa, restano ' || replace(round(v_resta - p_importo_cassa, 2)::text, '.', ',') || ' € da pagare in banca');
  return v_id;
end $$;
