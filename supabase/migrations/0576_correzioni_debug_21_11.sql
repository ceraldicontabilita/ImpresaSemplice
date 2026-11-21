-- 0576: correzioni dal controllo del 21/11/2026 (docs/DEBUG_21_11_2026.md).
-- E1: aggancia_fatture_estere() falliva ogni ora con «UPDATE requires a WHERE clause» (pg_safeupdate): l'ultimo UPDATE (testo «pagamento») non aveva WHERE.
--     Faceva fallire dopo_paypal_api() e quindi il lavoro orario paypal-sync (risposta 500 ogni ora): i movimenti PayPal si fermavano al 16/11/2026.
--     Correzione: l'UPDATE ora ha «where true» (stesso effetto: aggiorna tutte le righe, come voluto).
create or replace function public.aggancia_fatture_estere() returns integer
language plpgsql security definer set search_path to '' as $function$
declare n int; k int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  with c as (
    select f.documento_id, (array_agg(p.transaction_id order by p.data))[1] as pp, count(*) as quanti
    from public.fatture_estere f
    join public.paypal_movimenti p
      on p.valuta = f.valuta and p.netto = -f.totale
     and p.data between f.data - 5 and f.data + 30
     and lower(coalesce(p.controparte, '') || ' ' || coalesce(p.email, '')) like '%' || lower(substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})')) || '%'
     and not exists (select 1 from public.fatture_estere g where g.paypal_id = p.transaction_id)
    where f.paypal_id is null and f.movimento_id is null and f.totale > 0 and f.data is not null
      and substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})') is not null
    group by f.documento_id
  )
  update public.fatture_estere f set paypal_id = c.pp from c where c.documento_id = f.documento_id and c.quanti = 1;
  get diagnostics n = row_count;

  with c as (
    select f.documento_id, (array_agg(m.id order by m.data_contabile))[1] as mov, count(*) as quanti
    from public.fatture_estere f
    join public.movimenti_banca m
      on m.importo between -(f.totale + 2.00) and -f.totale
     and m.data_contabile between f.data - 5 and f.data + 45
     and lower(m.descrizione) like '%' || lower(substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})')) || '%'
    where f.movimento_id is null and f.paypal_id is null and f.valuta = 'EUR' and f.totale > 0 and f.data is not null
      and substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})') is not null
    group by f.documento_id
  )
  update public.fatture_estere f set movimento_id = c.mov
  from c where c.documento_id = f.documento_id and c.quanti = 1;
  get diagnostics k = row_count;

  update public.fatture_estere f set pagamento = case
      when f.paypal_id is not null then (
        select 'pagata con PayPal il ' || to_char(p.data, 'DD/MM/YYYY') || ' (' || p.transaction_id || ')'
          || case
               when p.finanziamento = 'conto' and q.movimento_banca_id is not null then
                 ', addebitata in banca il ' || (select to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                   from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = q.movimento_banca_id)
               when p.finanziamento = 'conto' then ', con addebito sul conto: movimento in banca non ancora trovato'
               when p.finanziamento = 'carta' then ', con la carta collegata a PayPal: si chiude con l''estratto della carta'
               when p.finanziamento = 'conversione' then ', convertita da euro sul conto PayPal'
               else ''
             end
        from public.paypal_movimenti p left join public.paypal_movimenti q on q.transaction_id = p.finanziamento_id
        where p.transaction_id = f.paypal_id)
      when f.movimento_id is not null then (select 'addebito in banca del ' || to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                                              || case when -m.importo > f.totale then ', con ' || replace(to_char(-m.importo - f.totale, 'FM9990.00'), '.', ',') || ' € di commissioni' else '' end
                                            from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = f.movimento_id)
      when f.metodo_letto = 'trattenuta sui versamenti' then 'trattenuta dal fornitore sui versamenti: nessun pagamento da cercare in banca'
      when f.metodo_letto = 'PayPal' then 'pagata con PayPal: movimento PayPal non ancora trovato (estratto PayPal o API)'
      when f.metodo_letto = 'eBay' then 'pagata su eBay: si aggancia con l''estratto della carta o del conto usato'
      when f.metodo_letto = 'carta' then 'pagata con carta: si aggancia con l''estratto della carta'
      when f.metodo_letto = 'addebito automatico' then 'addebito automatico: movimento in banca non trovato'
      else 'pagamento non trovato: banca, carta o PayPal'
    end
  where true;
  return n + k;
end $function$;

-- S1: carica_f24_semplificato(uuid) era una funzione SECURITY DEFINER eseguibile anche dal ruolo anonimo (chiunque con la chiave pubblica del sito) senza nessun controllo.
--     Passa a SECURITY INVOKER: chi la chiama da fuori (anonimo) non ha i permessi per leggere i testi dei documenti né scrivere i modelli F24;
--     la chiamano solo funzioni del database (leggi_f24_modelli, con i permessi del proprietario) e il server (ruolo service_role).
alter function public.carica_f24_semplificato(uuid) security invoker;
