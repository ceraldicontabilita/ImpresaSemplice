-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: contabilita_pagamenti_elettronici() (PayPal e carte dal 2026) e contabilita_giro() esteso (rapporto → banca → PayPal/carte), ogni 10 minuti.
-- PayPal: uscita con importo uguale a UNA sola fattura (finestra -5/+90 giorni) e nome controparte coerente col fornitore; carte: solo fatture già dichiarate pagate con carta.
-- Dichiarata → riconciliata con riferimento e data del movimento; mai doppioni; ambigui e non trovati restano fermi.
-- Esito del primo giro: 1 riga carta riconciliata (Amazon 82,61).
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113072248) ──
-- Pagamenti PayPal e con carta collegati alle fatture e alla Prima Nota (dal 2026). Regole prudenti, idempotenti, niente cancellato:
--  • PayPal: uscita con importo uguale al centesimo al totale (o netto da pagare) di UNA sola fattura ricevuta, data fra 5 giorni prima e 90 dopo la fattura,
--    e nome della controparte che contiene il primo nome significativo del fornitore. Si ignorano conversioni di valuta, prelievi e trasferimenti verso la banca.
--  • Carta (estratti Nexi): uscita con importo uguale a una fattura che il titolare ha già dichiarato pagata con carta (riga «dichiarato» senza movimento); data nella stessa finestra.
--  Se la fattura ha già una riga di prima nota «dichiarata»: diventa «riconciliata» con il riferimento e la data del movimento. Se non ne ha: si crea (registro carta, metodo carta,
--  fonte PayPal). Se è già riconciliata: non si tocca. Una fattura e un movimento si usano una volta sola.
create or replace function public.contabilita_pagamenti_elettronici() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare r record; v_pp integer := 0; v_pp_nuove integer := 0; v_carte integer := 0; v_pn bigint; v_ref text;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;

  -- PayPal
  for r in
    with pp as (select transaction_id, data, controparte, lordo from public.paypal_movimenti
                where lordo < 0 and data >= date '2026-01-01'
                  and tipo not in ('Conversione di valuta generica', 'Prelievo generico con carta', 'Bonifico bancario sul conto PayPal')
                  and coalesce(controparte, '') !~* 'trasferimento avviato'),
    cand as (select pp.transaction_id, pp.data, pp.lordo, f.id fid,
                    count(*) over (partition by pp.transaction_id) n_f, count(*) over (partition by f.id) n_m
             from pp join public.fatture f on f.verso = 'ricevuta' and not coalesce(f.nota_credito, false)
                  and abs(abs(coalesce(f.netto_da_pagare, f.totale)) - abs(pp.lordo)) <= 0.011 and pp.data between f.data - 5 and f.data + 90
             join public.soggetti s on s.id = f.soggetto_id
             join public.paypal_movimenti pm on pm.transaction_id = pp.transaction_id
             where exists (select 1 from regexp_split_to_table(lower(regexp_replace(s.denominazione, '[^A-Za-z0-9 ]', ' ', 'g')), '\s+') w
                           where length(w) > 3 and w not in ('s.r.l', 'spa', 'srl', 'snc', 'sas', 'italia', 'group', 'societa') and lower(coalesce(pm.controparte, '')) like '%' || w || '%'))
    select * from cand where n_f = 1 and n_m = 1
  loop
    v_ref := 'PayPal ' || r.transaction_id;
    if exists (select 1 from public.prima_nota where riferimento = v_ref and annullato_il is null) then continue; end if;
    select id into v_pn from public.prima_nota where fattura_id = r.fid and annullato_il is null and esito = 'dichiarato' order by id limit 1;
    if v_pn is not null then
      update public.prima_nota set esito = 'riconciliato', riferimento = v_ref, data = coalesce(data, r.data), nota = coalesce(nota || ' · ', '') || 'riconciliato con il movimento PayPal' where id = v_pn;
      v_pp := v_pp + 1;
    elsif not exists (select 1 from public.prima_nota where fattura_id = r.fid and annullato_il is null) then
      insert into public.prima_nota (registro, data, importo, fattura_id, riferimento, metodo, esito, nota, fonte)
      values ('carta', r.data, -abs(r.lordo), r.fid, v_ref, 'carta', 'riconciliato', 'pagamento PayPal collegato alla fattura', 'PayPal (collegamento automatico)');
      v_pp_nuove := v_pp_nuove + 1;
    end if;
  end loop;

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
  return jsonb_build_object('paypal_riconciliate', v_pp, 'paypal_nuove', v_pp_nuove, 'carte_riconciliate', v_carte);
end $$;
revoke all on function public.contabilita_pagamenti_elettronici() from public, anon;
grant execute on function public.contabilita_pagamenti_elettronici() to authenticated, service_role;

create or replace function public.contabilita_giro() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a record; b jsonb; c jsonb;
begin
  if auth.role() <> 'service_role' and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into a from public.prima_nota_da_report();
  b := public.contabilita_aggancia();
  c := public.contabilita_pagamenti_elettronici();
  return jsonb_build_object('rapporto_righe_nuove', a.righe_prima_nota, 'scarti_aperti', a.scarti_aperti) || b || c;
end $$;
