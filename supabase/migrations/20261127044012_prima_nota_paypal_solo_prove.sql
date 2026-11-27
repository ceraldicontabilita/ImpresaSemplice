CREATE OR REPLACE FUNCTION public.contabilita_pagamenti_elettronici()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r record; v_carte integer := 0; v_ref text;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;

  -- Le prove individuali sono consultabili nel fascicolo PayPal. Le proposte per
  -- importo, data e denominazione non registrano né modificano un pagamento.
  -- carte: solo se il titolare ha già dichiarato quella fattura pagata con carta
  for r in
    with m as (select documento_id, ordine, carta, data, importo from public.carte_movimenti where importo < 0 and data >= date '2026-01-01'),
    cand as (select m.*, p.id pn_id, count(*) over (partition by m.documento_id, m.ordine) n_p, count(*) over (partition by p.id) n_m
             from m join public.fatture f on f.verso = 'ricevuta' and abs(abs(coalesce(f.netto_da_pagare, f.totale)) - abs(m.importo)) <= 0.011 and m.data between f.data - 5 and f.data + 90
             join public.prima_nota p on p.fattura_id = f.id and p.annullato_il is null and p.esito = 'dichiarato' and p.registro = 'carta')
    select * from cand where n_p = 1 and n_m = 1
  loop
    v_ref := 'Carta ' || r.carta || ' ' || r.data || ' ' || r.importo;
    if exists (select 1 from public.prima_nota where riferimento = v_ref and annullato_il is null) then continue; end if;
    update public.prima_nota set esito = 'riconciliato', riferimento = v_ref, data = coalesce(data, r.data), nota = coalesce(nota || ' · ', '') || 'riconciliato con l''estratto della carta ' || r.carta where id = r.pn_id;
    v_carte := v_carte + 1;
  end loop;
  return jsonb_build_object('paypal_riconciliate', 0, 'paypal_nuove', 0, 'carte_riconciliate', v_carte);
end $function$;
