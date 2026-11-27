insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values
 ('fatture_estere','estratto_carta_id','carte_movimenti','documento_id','chiave esterna','Parte della chiave composta con estratto_carta_riga'),
 ('fatture_estere','estratto_carta_riga','carte_movimenti','ordine','chiave esterna','Parte della chiave composta con estratto_carta_id'),
 ('fatture_estere','estratto_sumup_id','documenti','id','chiave esterna','PDF che contiene la transazione della carta SumUp'),
 ('fatture_estere','movimento_sumup_codice','movimenti_sumup','codice','chiave esterna','Transazione della carta aziendale SumUp'),
 ('fatture_estere','resoconto_commissioni_id','sumup_versamenti_resoconti','documento_id','chiave esterna','Resoconto dei versamenti che documenta le commissioni'),
 ('fatture_estere','gmail_messaggio',null,null,'id esterno: non è un legame','ID messaggio Gmail verificato nella casella aziendale');

alter table public.fatture_estere
  add column gmail_casella text,
  add column gmail_messaggio text check (gmail_messaggio ~ '^[0-9a-f]{12,32}$'),
  add column ordine_fornitore text,
  add column estratto_carta_id uuid,
  add column estratto_carta_riga integer,
  add column movimento_sumup_codice text references public.movimenti_sumup(codice),
  add column estratto_sumup_id uuid references public.documenti(id),
  add column resoconto_commissioni_id uuid references public.sumup_versamenti_resoconti(documento_id),
  add constraint fatture_estere_riga_carta foreign key (estratto_carta_id, estratto_carta_riga)
    references public.carte_movimenti(documento_id, ordine) match full,
  add constraint fatture_estere_estratto_sumup check (estratto_sumup_id is null or movimento_sumup_codice is not null),
  add constraint fatture_estere_prova_un_solo_canale check
    (num_nonnulls(estratto_carta_id, movimento_sumup_codice, resoconto_commissioni_id) = 0 or
     num_nonnulls(estratto_carta_id, movimento_sumup_codice, resoconto_commissioni_id, movimento_id, paypal_id) = 1);
create unique index fatture_estere_singola_riga_carta on public.fatture_estere (estratto_carta_id,estratto_carta_riga) where estratto_carta_id is not null;
create unique index fatture_estere_singolo_movimento_sumup on public.fatture_estere (movimento_sumup_codice) where movimento_sumup_codice is not null;
create unique index fatture_estere_un_resoconto_mensile on public.fatture_estere (resoconto_commissioni_id) where resoconto_commissioni_id is not null;

CREATE OR REPLACE FUNCTION public.aggancia_fatture_estere()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  perform pg_advisory_xact_lock(hashtext('public.aggancia_fatture_estere'));
  -- Le congetture per importo o nome restano fuori dalle conferme automatiche.
  with candidati as (
    select f.documento_id, p.transaction_id,
           count(*) over (partition by f.documento_id) as per_fattura,
           count(*) over (partition by p.transaction_id) as per_pagamento
    from public.fatture_estere f
    join public.paypal_movimenti p on p.valuta = f.valuta and p.lordo = -f.totale
      and p.dati_api #>> '{transaction_info,transaction_status}' = 'S'
      and lower(p.dati_api #>> '{transaction_info,invoice_id}') = lower(trim(f.numero))
      and lower(trim(p.controparte)) = lower(trim(f.fornitore))
      and p.data between f.data - 45 and f.data + 90
    where length(trim(f.numero)) >= 4 and f.totale > 0
      and num_nonnulls(f.paypal_id,f.movimento_id,f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id) = 0
      and not exists (select 1 from public.fatture_estere altra where altra.paypal_id=p.transaction_id)
  )
  update public.fatture_estere f set paypal_id=c.transaction_id from candidati c
  where f.documento_id=c.documento_id and c.per_fattura=1 and c.per_pagamento=1;
  get diagnostics n = row_count;
  -- Il testo libero dell'estratto, anche con una somma vicina, richiede un riscontro documentale.
  with esiti as (select f.documento_id, case
      when f.estratto_carta_id is not null then 'Pagata con carta, riga ' || f.estratto_carta_riga || ' dell’estratto'
      when f.movimento_sumup_codice is not null then 'Pagata con carta SumUp, transazione ' || f.movimento_sumup_codice
      when f.resoconto_commissioni_id is not null then 'Commissioni trattenute sui versamenti, verificate nel resoconto mensile'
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
      when f.metodo_letto = 'PayPal' then 'PayPal indicato nel documento, transazione da verificare'
      when f.metodo_letto = 'eBay' then 'eBay indicato nel documento, transazione da verificare'
      when f.metodo_letto = 'carta' then 'Carta indicata nel documento, movimento da verificare'
      when f.metodo_letto = 'addebito automatico' then 'addebito automatico: movimento in banca non trovato'
      else 'pagamento non trovato: banca, carta o PayPal'
    end as pagamento from public.fatture_estere f)
  update public.fatture_estere f set pagamento=e.pagamento from esiti e
  where e.documento_id=f.documento_id and f.pagamento is distinct from e.pagamento;
  return n;
end $function$
;
CREATE OR REPLACE FUNCTION public.avvisi_fatture_estere()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  insert into public.avvisi (tipo, per, documento_id, testo, scadenza)
  select 'fattura_estera_integrazione', 'commercialista', f.documento_id,
         'Fattura estera di ' || f.fornitore || ' (' || f.paese || ', ' || f.id_iva || ')'
         || coalesce(' n. ' || f.numero, '') || coalesce(' del ' || to_char(f.data, 'DD/MM/YYYY'), '')
         || ', totale ' || coalesce(replace(to_char(f.totale, 'FM9999999990.00'), '.', ',') || ' ' || f.valuta, 'non letto')
         || ': ' || f.tipo_proposto || ', da trasmettere allo SDI entro il ' || to_char(f.scadenza_integrazione, 'DD/MM/YYYY')
         || case when f.data_ricezione is null then ' (data di ricezione non nota: scadenza calcolata dalla data della fattura)' else '' end || '.',
         f.scadenza_integrazione
  from public.fatture_estere f where not f.storica
  on conflict (tipo, documento_id) do nothing;
  get diagnostics n = row_count;

  insert into public.avvisi (tipo, per, documento_id, testo)
  select 'fattura_estera_pagamento', 'titolare', f.documento_id,
         'Fattura estera di ' || f.fornitore || coalesce(' n. ' || f.numero, '') || ': ' || f.pagamento || '.'
  from public.fatture_estere f
  where not f.storica and f.movimento_id is null and f.paypal_id is null and num_nonnulls(f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id) = 0 and f.metodo_letto is distinct from 'trattenuta sui versamenti'
  on conflict (tipo, documento_id) do update set testo = excluded.testo where public.avvisi.stato = 'aperto';

  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  from public.fatture_estere f
  where a.tipo = 'fattura_estera_pagamento' and a.documento_id = f.documento_id and a.stato = 'aperto'
    and (num_nonnulls(f.movimento_id,f.paypal_id,f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id)>0);
  return n;
end $function$
;
create or replace view public.fatture_estere_elenco with (security_invoker=true) as
 SELECT f.documento_id,
    f.fornitore,
    f.paese,
    f.id_iva,
    f.numero,
    f.data,
    f.valuta,
    f.imponibile,
    f.imposta,
    f.totale,
    f.inversione_contabile,
    f.servizi,
    f.tipo_proposto,
    f.data_ricezione,
    f.fonte_ricezione,
    f.scadenza_integrazione,
    f.metodo_letto,
    f.movimento_id,
    f.pagamento,
    f.storica,
    f.anomalia,
    f.letto_il,
    f.paypal_id,
    d.nome_file,
    ( SELECT p.drive_id
           FROM documenti_posizioni p
          WHERE p.documento_id = f.documento_id
          ORDER BY p.id
         LIMIT 1) AS drive_id,
    m.data_contabile AS data_pagamento,
    - m.importo AS importo_pagato,
    pp.data AS data_paypal,
    pp.finanziamento AS finanziamento_paypal,
    ( SELECT a.testo
           FROM avvisi a
          WHERE a.documento_id = f.documento_id AND a.tipo = 'fattura_estera_integrazione'::text AND a.stato = 'aperto'::text) AS avviso_commercialista,
    ( SELECT a.testo
           FROM avvisi a
          WHERE a.documento_id = f.documento_id AND a.tipo = 'fattura_estera_pagamento'::text AND a.stato = 'aperto'::text) AS avviso_pagamento,
    f.gmail_casella, f.gmail_messaggio, f.ordine_fornitore, f.estratto_carta_riga, f.movimento_sumup_codice,
    cm.data as data_carta, su.data as data_sumup, sr.periodo_inizio as periodo_commissioni_dal,
    sr.periodo_fine as periodo_commissioni_al,
    case when f.estratto_carta_id is not null then 'Carta'
         when f.movimento_sumup_codice is not null then 'Carta SumUp'
         when f.resoconto_commissioni_id is not null then 'Trattenuta sui versamenti' end as canale_prova,
    (select p.drive_id from public.documenti_posizioni p
     where p.documento_id=coalesce(f.estratto_carta_id,f.estratto_sumup_id,f.resoconto_commissioni_id)
     order by p.id limit 1) as drive_prova_pagamento
   FROM fatture_estere f
     JOIN documenti d ON d.id = f.documento_id
     LEFT JOIN movimenti_banca m ON m.id = f.movimento_id
     LEFT JOIN paypal_movimenti pp ON pp.transaction_id = f.paypal_id
   left join public.carte_movimenti cm on (cm.documento_id, cm.ordine)=(f.estratto_carta_id,f.estratto_carta_riga)
   left join public.movimenti_sumup su on su.codice=f.movimento_sumup_codice
   left join public.sumup_versamenti_resoconti sr on sr.documento_id=f.resoconto_commissioni_id;
