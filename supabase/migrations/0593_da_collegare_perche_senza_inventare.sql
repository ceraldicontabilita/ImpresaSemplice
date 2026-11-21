-- 0593: «Da collegare»: il «perché» dice solo quello che è stato cercato e non trovato, senza indovinare lo strumento di pagamento (titolare, 21/11/2026).
-- Errore trovato: per Timas Ascensori 2051 (153,72 €) la pagina scriveva «Bonifico non trovato» perché l'XML indica MP05; ma la modalità scritta nell'XML non è una prova (il metodo si legge dall'anagrafica
-- del fornitore: qui «banca», che può essere bonifico, assegno o altro). Ora il testo elenca le fonti cercate con i numeri veri (banca, assegni, SumUp, PayPal, note di credito del fornitore) e,
-- se non c'è nulla, scrive «non si sa con quale strumento sia stato pagato». Le classi restano le stesse (filtri), cambiano i testi.
create or replace view public.fatture_da_collegare_dettaglio with (security_invoker = true) as
with u as (select max(data_contabile) as ultimo from public.movimenti_banca),
d as (
  select c.id as fattura_id, c.numero, c.data, c.soggetto_id, c.denominazione, c.stato, c.metodo, c.dovuto, c.collegato, c.dichiarato,
         round(c.dovuto - c.collegato - c.dichiarato, 2) as resta,
         sc.scadenza, sc.modalita
  from public.fatture_pagamento_controllo c
  left join lateral (select min(x.scadenza) as scadenza, string_agg(distinct x.modalita, ', ') as modalita
                       from public.fatture_scadenze x where x.fattura_id = c.id) sc on true
  where c.stato in ('banca_da_collegare', 'misto_da_decidere', 'pagata_in_parte', 'senza_metodo', 'cassa_da_verificare')
), r as (
  select d.*,
    (select count(*) from public.movimenti_banca m where m.importo < 0 and abs(-m.importo - d.resta) < 0.02 and m.data_contabile >= d.data - 10) as n_banca,
    (select count(*) from public.assegni a where a.importo is not null and abs(a.importo - d.resta) < 0.02) as n_assegni,
    (select count(*) from public.movimenti_sumup s where s.importo < 0 and abs(-s.importo - d.resta) < 0.02 and s.data >= d.data - 10) as n_sumup,
    (select count(*) from public.paypal_movimenti p where p.netto < 0 and abs(-p.netto - d.resta) < 0.02 and p.data >= d.data - 10) as n_paypal,
    (select count(*) from public.fatture nc where nc.soggetto_id = d.soggetto_id and (coalesce(nc.nota_credito, false) or nc.tipo_documento in ('TD04', 'TD08')) and nc.data >= date '2026-01-01') as n_note_credito
  from d
)
select r.fattura_id, r.numero, r.data, r.soggetto_id, r.denominazione, r.stato, r.metodo, r.dovuto, r.collegato, r.dichiarato, r.resta,
       r.scadenza, r.modalita,
       case r.modalita when 'MP01' then 'contanti' when 'MP02' then 'assegno' when 'MP05' then 'bonifico' when 'MP08' then 'carta di pagamento'
            when 'MP12' then 'Ri.Ba.' when 'MP18' then 'bollettino bancario' when 'MP19' then 'addebito SEPA' when 'MP20' then 'addebito SEPA' else r.modalita end as modalita_nome,
       u.ultimo as ultimo_movimento_banca,
       case
         when r.stato = 'pagata_in_parte' then 'parziale'
         when r.stato = 'cassa_da_verificare' then 'contanti_da_verificare'
         when r.scadenza > u.ultimo or (r.scadenza is null and r.data >= u.ultimo) then 'non_ancora_scaduta'
         when r.modalita = 'MP01' then 'contanti_in_fattura'
         when r.modalita = 'MP02' then 'assegno_non_trovato'
         when r.modalita = 'MP08' then 'carta'
         when r.modalita = 'MP05' then 'bonifico_non_trovato'
         when r.modalita in ('MP12', 'MP18', 'MP19', 'MP20') then 'addebito_non_trovato'
         else 'senza_modalita'
       end as classe,
       case
         when r.stato = 'pagata_in_parte' then 'Pagata solo in parte: restano ' || replace(r.resta::text, '.', ',') || ' €. Può mancare un pagamento, o esserci un reso, uno sconto o una nota di credito.'
         when r.stato = 'cassa_da_verificare' then 'Il fornitore è «cassa» nelle regole, ma nell''app di Valerio questa fattura non risulta pagata in contanti (non c''è, o è un altro metodo). Se l''hai pagata in cassa, dichiarala in Prima nota.'
         when r.scadenza > u.ultimo or (r.scadenza is null and r.data >= u.ultimo) then 'Non ancora scaduta (l''ultimo movimento in banca è del ' || to_char(u.ultimo, 'DD/MM/YYYY') || '): nessun problema per ora.'
         else 'Metodo del fornitore nelle regole: ' || coalesce(r.metodo, 'non scritto') || '. La fattura (XML) scrive «' || coalesce(case r.modalita when 'MP01' then 'contanti' when 'MP02' then 'assegno' when 'MP05' then 'bonifico' when 'MP08' then 'carta di pagamento' when 'MP12' then 'Ri.Ba.' when 'MP18' then 'bollettino bancario' when 'MP19' then 'addebito SEPA' when 'MP20' then 'addebito SEPA' else r.modalita end, 'nessuna modalità') || '»: è solo quanto dichiarato dal fornitore, non una prova. '
              || 'Cercato un pagamento da ' || replace(r.resta::text, '.', ',') || ' €: banca ' || r.n_banca || ', assegni ' || r.n_assegni || ', SumUp ' || r.n_sumup || ', PayPal ' || r.n_paypal || '. Note di credito di questo fornitore nel 2026: ' || r.n_note_credito || '. '
              || case when r.n_banca + r.n_assegni + r.n_sumup + r.n_paypal = 0 then 'Nessun pagamento trovato: non si sa con quale strumento sia stato pagato.' else 'Ci sono movimenti con lo stesso importo: da controllare e collegare.' end
       end as perche
from r cross join u;
alter view public.fatture_da_collegare_dettaglio set (security_invoker = true);
