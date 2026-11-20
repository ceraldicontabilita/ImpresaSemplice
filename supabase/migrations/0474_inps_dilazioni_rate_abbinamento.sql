-- Rate delle dilazioni INPS: abbinamento ai pagamenti corretto (titolare, 20/11/2026)
-- Difetti di inps_dilazioni_abbina():
--  1) lo stesso pagamento è in archivio due volte (quietanza dell'Agenzia e copia della banca):
--     due rate diverse potevano prendere le due copie dello stesso pagamento;
--  2) la finestra finiva 90 giorni dopo la scadenza: una rata pagata più tardi restava senza pagamento
--     o prendeva un pagamento non suo (ottava rata della dilazione del 02/12/2020: scadenza 17/07/2021,
--     pagata il 28/12/2021);
--  3) serviva l'importo identico: le rate pagate con qualche euro di differenza restavano «non pagate»
--     (dilazione del 10/09/2025: rate da 1.477,00 pagate 1.472,00).
-- Ora: un pagamento vale una volta sola (stessa data, stesso saldo, stessi totali = stesso pagamento,
-- salvo due quietanze o due copie di banca con protocolli diversi); si prende il primo pagamento libero
-- in ordine di data, da 40 giorni prima a 200 giorni dopo la scadenza, con importo entro l'1%;
-- a parità vale la quietanza. Nuove colonne: importo_pagato e nota.

alter table public.inps_dilazioni_rate add column if not exists importo_pagato numeric;
alter table public.inps_dilazioni_rate add column if not exists nota text;

create or replace function public.inps_dilazioni_abbina()
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare r record; v_f uuid; v_d date; v_i numeric; v_n integer := 0;
begin
  if not public.ammesso() and auth.role() <> 'service_role' then raise exception 'accesso non consentito'; end if;
  for r in select protocollo, n, totale, scadenza from public.inps_dilazioni_rate where f24_id is null order by scadenza, n loop
    select f2.id, f2.data_versamento, fr.debito into v_f, v_d, v_i
      from public.f24 f2 join public.f24_righe fr on fr.f24_id = f2.id
     where not f2.personale and fr.sezione = 'INPS' and fr.codice = 'RC01'
       and fr.debito between r.totale * 0.99 and r.totale * 1.01
       and f2.data_versamento between r.scadenza - 40 and r.scadenza + 200
       and not exists (
             select 1
               from public.inps_dilazioni_rate x
               join public.f24 g on g.id = x.f24_id
              where g.id = f2.id
                 or (g.data_versamento = f2.data_versamento and g.saldo = f2.saldo
                     and g.totale_debito is not distinct from f2.totale_debito
                     and g.totale_credito is not distinct from f2.totale_credito
                     and not (g.fonte like 'quietanza%' and f2.fonte like 'quietanza%' and g.protocollo <> f2.protocollo)
                     and not (g.fonte like 'F24 allo sportello%' and f2.fonte like 'F24 allo sportello%'
                              and g.protocollo not like 'SPORTELLO%' and f2.protocollo not like 'SPORTELLO%'
                              and g.protocollo <> f2.protocollo)))
     order by f2.data_versamento, (f2.fonte like 'quietanza%') desc, f2.id
     limit 1;
    if v_f is not null then
      update public.inps_dilazioni_rate set f24_id = v_f, pagata_il = v_d, importo_pagato = v_i where protocollo = r.protocollo and n = r.n;
      v_n := v_n + 1;
    end if;
    v_f := null; v_d := null; v_i := null;
  end loop;
  return v_n;
end $function$;

-- si rifà l'abbinamento da capo con la regola nuova
update public.inps_dilazioni_rate set f24_id = null, pagata_il = null, importo_pagato = null, nota = null where f24_id is not null;
select public.inps_dilazioni_abbina();

-- dilazione del 14/02/2020: una rata da 1.312,00 è stata pagata in due pezzi (533,16 il 03/07/2020 e 799,00 il 13/10/2020)
update public.inps_dilazioni_rate r
   set f24_id = (select f.id from public.f24 f join public.f24_righe fr on fr.f24_id = f.id
                  where fr.sezione = 'INPS' and fr.codice = 'RC01' and fr.debito = 799.00 and f.data_versamento = date '2020-10-13'
                  order by (f.fonte like 'quietanza%') desc, f.id limit 1),
       pagata_il = date '2020-10-13', importo_pagato = 1332.16,
       nota = 'pagata in due pezzi: 533,16 il 03/07/2020 e 799,00 il 13/10/2020'
 where r.protocollo = 'INPS.5100.14/02/2020.0079479' and r.f24_id is null
   and r.n = (select max(n) from public.inps_dilazioni_rate z where z.protocollo = r.protocollo and z.f24_id is null)
   and (select count(*) from public.inps_dilazioni_rate z where z.protocollo = r.protocollo and z.f24_id is null) = 1;

create or replace view public.inps_dilazioni_rate_stato with (security_invoker = true) as
 select protocollo, n, quota_capitale, quota_interessi, totale, scadenza, f24_id, pagata_il, importo_pagato, nota
   from public.inps_dilazioni_rate;

-- promemoria 89: secondo punto (15,00 euro pagati in meno sulla dilazione del 10/09/2025); testo completo nel database
