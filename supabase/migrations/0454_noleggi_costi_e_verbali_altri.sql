-- 0454: fogli rimasti di «Dati_noleggi_gestionale.xlsx» (19-20/11/2026).
-- COSTI DA FATTURE: copiati nelle tabelle di appoggio e confrontati con le nostre fatture e con la banca (vista noleggi_costi_verificati).
-- VERBALI ALTRI: scoperto che i 66 verbali dell'elenco non sono tutti: altri 68 numeri risultano dai nostri documenti (soprattutto ricevute di bonifico)
--   senza il documento del verbale. La vista verbali_altri li mette insieme ai verbali del vecchio gestionale, con la prova del pagamento.
-- NON importati (motivo): Collegamenti, Documenti trovati, Documenti senza verbale, Non scaricabili usano Drive ID di un'altra copia di Drive che non è nel nostro inventario
--   (0 su 34 controllati) e i numeri sono già nei nostri documenti; Verbali senza documenti sono segnaposto del vecchio gestionale (VERB-xxxx, nomi di file).
-- Nessun drop, nessuna cancellazione.

create table if not exists public.import_noleggi_costi (
  id bigint generated always as identity primary key, targa text not null, categoria text not null, data_fattura date not null, fattura text not null, fornitore text,
  voci text, imponibile numeric, iva numeric, totale numeric, pagata_nel_file boolean, provata_in_banca_nel_file boolean, importato_il timestamptz not null default now());
alter table public.import_noleggi_costi enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'import_noleggi_costi' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.import_noleggi_costi for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
insert into public.import_noleggi_costi (targa,categoria,data_fattura,fattura,fornitore,voci,imponibile,iva,totale,pagata_nel_file,provata_in_banca_nel_file)
select targa, categoria, data_fattura::date, fattura, fornitore, voci, imponibile::numeric, iva::numeric, totale::numeric, pagata_nel_file::boolean, provata_in_banca_nel_file::boolean from (values
('GX037HJ','canoni','2026-04-17','INR0537654','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-06-01 2026-06-30 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-05-17','INR0683381','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-07-01 2026-07-31 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-08-12','INR1117659','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-10-01 2026-10-31 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-09-17','INR1272035','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-11-01 2026-11-30 697.00',697,153.34,850.34,false,null),
('GX037HJ','canoni','2026-06-17','INR0831586','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-08-01 2026-08-31 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-07-17','INR0977772','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-09-01 2026-09-30 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-03-17','INR0391666','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-05-01 2026-05-31 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-02-17','INR0250157','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-04-01 2026-04-30 697.00',697,153.34,850.34,true,true),
('GX037HJ','canoni','2026-01-17','INR0110856','ALD Automotive Italia S.r.l.','CANONE DI NOLEGGIO GX037HJ BMW X1 SDRIVE 18D X-LINE DCT FP 6074667 2026-03-01 2026-03-31 697.00',697,153.34,850.34,true,true),
('GX037HJ','bollo','2026-05-21','RLR0222312','ALD Automotive Italia S.r.l.','Addebito tassa di proprieta pagata periodo dal 01/05/2026 al 31/08/2026 22305148 126.90',126.9,0,126.9,true,null),
('GX037HJ','bollo','2026-01-26','RLR0013933','ALD Automotive Italia S.r.l.','Addebito tassa di proprieta pagata periodo dal 01/01/2026 al 30/04/2026 21009207 126.90',126.9,0,126.9,true,null),
('GW980EP','canoni','2026-02-11','FC0013354448','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-04-13','FC0013714644','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-01-12','FC0013208827','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-06-11','FC0014012904','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-07-13','FC0014215349','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-05-11','FC0013856890','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-03-11','FC0013551150','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-08-11','FC0014381217','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','canoni','2026-09-11','FC0014536148','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Canone di Locazione 373.60; GW980EP Canone Servizi 308.57',682.17,150.08,832.25,true,true),
('GW980EP','bollo','2026-06-11','FT0014095324','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Rifatturazione (002) Tasse automobilistiche Bollo/Superbollo (01/05/2026-31/08/2026) 161.56',161.56,0,161.56,true,null),
('GW980EP','bollo','2026-02-11','FT0013431099','ARVAL SERVICE LEASE ITALIA SPA','GW980EP Rifatturazione (002) Tasse automobilistiche Bollo/Superbollo (01/01/2026-30/04/2026) 161.56',161.56,0,161.56,true,null),
('GW980EP','costi_extra','2026-06-11','FT0014095324','ARVAL SERVICE LEASE ITALIA SPA','Imposta di bollo 2.00',2,0,2,true,null),
('GW980EP','costi_extra','2026-02-11','FT0013431099','ARVAL SERVICE LEASE ITALIA SPA','Imposta di bollo 2.00',2,0,2,true,null),
('HB411GV','canoni','2026-01-09','0000202610077057','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-02-09','0000202610239916','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-03-09','0000202610430648','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-05-08','0000202610793262','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-07-07','0000202611127983','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-06-09','0000202610944382','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-09-08','0000202611470021','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','canoni','2026-04-09','0000202610615118','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,false,null),
('HB411GV','canoni','2026-08-07','0000202611306589','Leasys Italia S.p.A','CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport 641.64; CANONE SERVIZIO HB411GV X3 xDrive 20d Msport 275.97',917.61,201.87,1119.48,true,null),
('HB411GV','bollo','2026-03-20','0000202610458640','Leasys Italia S.p.A','HB411GV X3 xDrive 20d Msport 116.00',116,0,116,true,null),
('HB411GV','bollo','2026-06-18','0000202610971627','Leasys Italia S.p.A','HB411GV X3 xDrive 20d Msport 156.60',156.6,0,156.6,true,null),
('GG782PN','riparazioni','2026-01-29','0000202610150904','Leasys Italia S.p.A','GG782PN STELVIO 2.2 Turbo Diesel 190CV Sprint AT 500.00',500,0,500,true,null)
) v(targa,categoria,data_fattura,fattura,fornitore,voci,imponibile,iva,totale,pagata_nel_file,provata_in_banca_nel_file) where not exists (select 1 from public.import_noleggi_costi);

create or replace view public.noleggi_costi_verificati with (security_invoker = true) as
select x.targa, x.categoria, x.data_fattura, x.fattura, x.fornitore, x.voci, x.imponibile, x.iva, x.totale, x.pagata_nel_file, x.provata_in_banca_nel_file,
       case when f.id is not null then 'fattura in archivio'
            when exists (select 1 from public.noleggi_fatture_targa n where n.numero = x.fattura) then 'fattura nota da scheda o XML (non in fatture)'
            else 'fattura non trovata' end as fattura_da_noi,
       case when f.id is not null and c.stato = 'pagata_in_banca' then 'pagata in banca (collegata)'
            when f.id is not null and c.stato in ('pagata_dichiarata', 'pagata_differenza_minima') then 'pagata (dichiarata o con differenza minima)'
            when exists (select 1 from public.noleggi_pagamenti p where x.fattura = any(p.fatture_citate)) then 'citata da un bonifico'
            else 'nessun pagamento trovato' end as pagamento_da_noi
from public.import_noleggi_costi x
left join public.fatture f on f.numero = x.fattura and f.verso = 'ricevuta'
left join public.fatture_pagamento_controllo c on c.id = f.id;

create or replace view public.verbali_altri with (security_invoker = true) as
with cov as (select * from public.verbali_copertura where not in_verbali_controllo),
xl as (select x.*, case when x.targa = 'QW980EP' then 'GW980EP' else x.targa end as targa_ok
         from public.import_noleggi_verbali x
        where x.numero is not null and not exists (select 1 from public.verbali_controllo v where v.numero = x.numero)),
nums as (select numero_verbale as numero from cov union select numero from xl),
pay as (select l.numero_verbale as numero, max(l.data_pagamento) as pagato_il, max(l.importo_pagato) as importo,
               bool_or(l.sottotipo ilike 'quietanza bancaria%') as da_banca
          from public.verbali_letti l
         where l.data_pagamento is not null and l.importo_pagato is not null and l.esito_pagamento is distinct from 'presa in carico'
         group by l.numero_verbale),
pp as (select p.verbale, regexp_replace(coalesce(p.oggetto, ''), '\s', '', 'g') as oggetto_norm, p.data_pagamento, p.importo, p.totale from public.pagopa_pagamenti_elenco p)
select n.numero,
       coalesce(c.targa, x.targa_ok) as targa,
       (vp.targa is not null) as veicolo_personale,
       coalesce(c.data_violazione, x.data_infrazione) as data_infrazione,
       x.importo as importo_nel_file,
       coalesce(c.n_documenti, 0) as n_documenti,
       array_to_string(c.sottotipi, '; ') as documenti,
       coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) as pagato_il,
       coalesce(y.importo, ppp.importo, coalesce(x.importo_pagato, x.importo)) as importo_pagato,
       case when y.numero is not null and y.da_banca then 'ricevuta della banca letta'
            when y.numero is not null then 'ricevuta PagoPA letta'
            when ppp.data_pagamento is not null then 'ricevuta PagoPA letta'
            when x.data_pagamento is not null then 'solo vecchio gestionale (non provato)'
            else null end as prova,
       (x.numero is not null) as nel_vecchio_gestionale,
       x.driver as driver_nel_file,
       exists (select 1 from public.movimenti_banca m
                where m.importo < 0 and m.data_contabile between coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) - 4 and coalesce(y.pagato_il, ppp.data_pagamento, x.data_pagamento) + 4
                  and (-m.importo = coalesce(y.importo, ppp.importo, x.importo_pagato, x.importo) or -m.importo = ppp.totale)) as movimento_in_banca
from nums n
left join cov c on c.numero_verbale = n.numero
left join xl x on x.numero = n.numero
left join pay y on y.numero = n.numero
left join lateral (select * from pp where pp.verbale = n.numero or (pp.verbale is null and pp.oggetto_norm like '%' || n.numero || '%') order by pp.data_pagamento desc limit 1) ppp on true
left join public.veicoli_personali vp on vp.targa = coalesce(c.targa, x.targa_ok);

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Verbali: altri 68 numeri nei documenti, senza il verbale (20/11/2026)',
$t$Controllando i fogli rimasti del vecchio gestionale ho scoperto che l'elenco dei verbali della pagina (66) non è completo: dai nostri documenti risultano altri 68 numeri di verbale che hanno ricevute o avvisi ma non il documento del verbale (la maggior parte pagati con bonifici da 18,20 € o 26 €: importi ridotti).
Ora la pagina «Verbali dei noleggi» li mostra in una sezione a parte («Altri verbali»), con la prova del pagamento (ricevuta letta e movimento in banca) e, dove c'è, la data dell'infrazione dal vecchio gestionale. Nessun numero è inventato.
Dei fogli del file: Costi da fatture confrontato con le nostre fatture e la banca; Collegamenti, Documenti trovati, Documenti senza verbale e Non scaricabili NON importati: usano gli identificativi di un'altra copia di Drive che non c'è nel nostro inventario (0 su 34 controllati) e i numeri sono già nei nostri documenti; «Verbali senza documenti» contiene solo segnaposto del vecchio gestionale.
Domanda: i verbali con importo ridotto (18,20 €, 26 €) pagati entro 5 giorni sono tutti già chiusi, o ce ne sono di non pagati che il vecchio gestionale non vede?$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Verbali: altri 68 numeri%');
