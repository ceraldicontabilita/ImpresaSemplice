-- 0346: collegamento automatico delle fatture pagate con PayPal (19/11/2026, richiesta del titolare: «devi essere tu a controllare PayPal»).
-- Caso: fattura Aruba 36,48 € del 26/09/2026. In banca c'è solo «SDD CORE … PAYPAL EUROPE» del 29/09; in PayPal (paypal_movimenti) c'è il pagamento
-- «Ordine Servizi Aruba» -36,48 € del 26/09 e, lo stesso giorno, il bonifico sul conto PayPal +36,48 € già agganciato a quel movimento di banca.
-- Regola (certa, tutte le condizioni): fattura ricevuta del 2026 ancora «banca_da_collegare»; pagamento PayPal in uscita con lo stesso importo al centesimo,
-- da 5 giorni prima a 30 dopo la data della fattura; il nome del fornitore (prima parola, almeno 4 lettere) compare nella controparte o nell'email PayPal;
-- addebito di PayPal in banca con lo stesso importo, agganciato, da 3 giorni prima a 3 dopo il pagamento; un solo candidato per fattura e per movimento.
-- Il collegamento è registrato con esito «automatico» e il motivo che spiega la catena; si ritira con banca_scollega come gli altri.
-- La funzione la chiama anche la pagina «Da collegare» quando si apre. Nessuna parola di cancellazione.
create or replace function public.banca_collega_paypal()
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer := 0; r record;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  for r in
    with da as (
      select c.id as fattura_id, c.numero, c.data, c.dovuto,
             lower(split_part(regexp_replace(c.denominazione, '[^A-Za-z0-9 ]', ' ', 'g'), ' ', 1)) as nome1
      from public.fatture_pagamento_controllo c
      where c.stato = 'banca_da_collegare' and c.dovuto > 0
    ), cand as (
      select d.fattura_id, d.numero, d.data, d.dovuto, p.transaction_id, p.data as data_pp, p.controparte, g.movimento_banca_id as movimento_id,
             g.transaction_id as fondo
      from da d
      join public.paypal_movimenti p on p.lordo < 0 and abs(p.lordo) = d.dovuto and p.data between d.data - 5 and d.data + 30
        and length(d.nome1) >= 4 and lower(coalesce(p.controparte, '') || ' ' || coalesce(p.email, '')) like '%' || d.nome1 || '%'
      join public.paypal_movimenti g on g.lordo = abs(p.lordo) and g.movimento_banca_id is not null and g.data between p.data - 3 and p.data + 3
      where not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.movimento_id = g.movimento_banca_id or b.fattura_id = d.fattura_id))
    ), unici as (
      select * from cand
      where (select count(*) from cand c2 where c2.fattura_id = cand.fattura_id) = 1
        and (select count(*) from cand c3 where c3.movimento_id = cand.movimento_id) = 1
    )
    select * from unici
  loop
    insert into public.banca_collegamenti (fonte, movimento_id, fattura_id, importo, esito, motivo)
    values ('banca', r.movimento_id, r.fattura_id, r.dovuto, 'automatico',
      'PayPal: pagamento a «' || coalesce(r.controparte, '') || '» del ' || to_char(r.data_pp, 'DD/MM/YYYY') || ' (transazione ' || r.transaction_id
      || ') coperto dall''addebito di PayPal in banca (bonifico sul conto PayPal ' || r.fondo || ')');
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function public.banca_collega_paypal() from public, anon;
grant execute on function public.banca_collega_paypal() to authenticated;
