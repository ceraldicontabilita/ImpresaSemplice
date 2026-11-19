-- 0348: vista dei movimenti di banca con la loro spiegazione (19/11/2026, richiesta del titolare: la pagina «Riconciliazione banca» non dava informazioni utili).
-- Prima la pagina guardava solo la prima nota (253 movimenti su 2.014) e solo i primi 1.000: «870 da chiarire» era un numero senza senso.
-- Ora per ogni movimento dal 2026 si cerca da solo chi lo spiega, in quest'ordine:
--   fattura collegata (banca_collegamenti), registrazione in prima nota, F24 con quietanza (stesso importo e data di incasso),
--   pagamento PayPal agganciato, incasso POS (SumUp, Numia, Nexi), commissioni e spese della banca, stipendi.
-- Se nessuna regola lo spiega, «spiegazione» è null: è l'unico elenco che il titolare deve guardare.
-- La vista è «security_invoker». Nessuna parola di cancellazione.
create or replace view public.banca_movimenti_spiegati with (security_invoker = true) as
select m.id, m.data_contabile, m.importo, m.descrizione,
  case
    when exists (select 1 from public.banca_collegamenti b where b.movimento_id = m.id and b.annullato_il is null) then 'fattura'
    when exists (select 1 from public.prima_nota p where p.movimento_id = m.id and p.annullato_il is null) then 'prima nota'
    when exists (select 1 from public.f24 f where m.importo = -(f.totale_debito - f.totale_credito)
                 and m.descrizione ilike '%DATA INCASSO ' || to_char(f.data_versamento, 'DD/MM/YYYY') || '%') then 'F24'
    when exists (select 1 from public.paypal_movimenti p where p.movimento_banca_id = m.id) then 'PayPal'
    when m.descrizione ~* 'sumup|numia|nexi|incasso pos|accredito pos' then 'incasso POS'
    when m.descrizione ~* 'comm\.|commissioni|imposta di bollo|bollo|canone|competenze|spese tenuta|spese di' then 'commissioni e spese'
    when m.descrizione ~* 'stipend' then 'stipendi'
    else null
  end as spiegazione
from public.movimenti_banca m
where m.data_contabile >= '2026-01-01';
grant select on public.banca_movimenti_spiegati to authenticated;
