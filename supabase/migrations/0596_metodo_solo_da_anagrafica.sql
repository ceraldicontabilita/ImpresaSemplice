-- 0596: il mezzo di pagamento della fattura (modalità scritta nell'XML, MP01, MP05…) non si legge più, mai (titolare, 21/11/2026).
-- Il metodo di pagamento è solo quello impostato nell'anagrafica del fornitore (fornitori_anagrafica / fornitori_metodi_pagamento).
-- 1) la vista «da collegare» non legge più fatture_scadenze: classi e testo «perché» nascono dal metodo del fornitore e dai pagamenti trovati.
--    Le colonne scadenza, modalita, modalita_nome restano (altre viste le selezionano) ma valgono sempre vuoto.
-- 2) il caricamento delle fatture XML non salva più la modalità di pagamento (resta la tabella, la colonna resta vuota per le nuove).
create or replace view public.fatture_da_collegare_dettaglio with (security_invoker = true) as
with u as (select max(data_contabile) as ultimo from public.movimenti_banca),
d as (
  select c.id as fattura_id, c.numero, c.data, c.soggetto_id, c.denominazione, c.stato, c.metodo, c.dovuto, c.collegato, c.dichiarato,
         round(c.dovuto - c.collegato - c.dichiarato, 2) as resta
    from public.fatture_pagamento_controllo c
   where c.stato = any (array['banca_da_collegare', 'misto_da_decidere', 'pagata_in_parte', 'senza_metodo', 'cassa_da_verificare'])
),
r as (
  select d.*,
    (select count(*) from public.movimenti_banca m where m.importo < 0 and abs((- m.importo) - d.resta) < 0.02 and m.data_contabile >= (d.data - 10)) as n_banca,
    (select count(*) from public.assegni a where a.importo is not null and abs(a.importo - d.resta) < 0.02) as n_assegni,
    (select count(*) from public.movimenti_sumup s where s.importo < 0 and abs((- s.importo) - d.resta) < 0.02 and s.data >= (d.data - 10)) as n_sumup,
    (select count(*) from public.paypal_movimenti p where p.netto < 0 and abs((- p.netto) - d.resta) < 0.02 and p.data >= (d.data - 10)) as n_paypal,
    (select count(*) from public.fatture nc where nc.soggetto_id = d.soggetto_id and (coalesce(nc.nota_credito, false) or nc.tipo_documento = any (array['TD04', 'TD08'])) and nc.data >= date '2026-01-01') as n_note_credito
  from d
)
select r.fattura_id, r.numero, r.data, r.soggetto_id, r.denominazione, r.stato, r.metodo, r.dovuto, r.collegato, r.dichiarato, r.resta,
  null::date as scadenza, null::text as modalita, null::text as modalita_nome,
  u.ultimo as ultimo_movimento_banca,
  case
    when r.stato = 'pagata_in_parte' then 'parziale'
    when r.stato = 'cassa_da_verificare' then 'contanti_da_verificare'
    when r.data >= u.ultimo then 'recente'
    when r.stato = 'banca_da_collegare' then 'banca_non_trovato'
    when r.stato = 'misto_da_decidere' then 'metodo_misto'
    else 'senza_metodo'
  end as classe,
  case
    when r.stato = 'pagata_in_parte' then 'Pagata solo in parte: restano ' || replace(r.resta::text, '.', ',') || ' €. Può mancare un pagamento, o esserci un reso, uno sconto o una nota di credito.'
    when r.stato = 'cassa_da_verificare' then 'Il fornitore è «cassa» nell''anagrafica, ma nell''app di Valerio questa fattura non risulta pagata in contanti (non c''è, o è un altro metodo). Se l''hai pagata in cassa, confermala qui sotto.'
    when r.data >= u.ultimo then 'Fattura recente (non è anteriore all''ultimo movimento in banca, del ' || to_char(u.ultimo, 'DD/MM/YYYY') || '): il pagamento può non essere ancora arrivato.'
    else 'Metodo del fornitore (anagrafica): ' || coalesce(r.metodo, 'non scritto') || '. Cercato un pagamento da ' || replace(r.resta::text, '.', ',')
         || ' €: banca ' || r.n_banca || ', assegni ' || r.n_assegni || ', SumUp ' || r.n_sumup || ', PayPal ' || r.n_paypal
         || '. Note di credito di questo fornitore nel 2026: ' || r.n_note_credito || '. '
         || case when r.metodo is null then 'Il metodo del fornitore non è scritto: si imposta nell''anagrafica fornitori.'
                 when r.metodo = 'misto' then 'Il fornitore è «misto»: si decide fattura per fattura.'
                 when (r.n_banca + r.n_assegni + r.n_sumup + r.n_paypal) = 0 then 'Nessun pagamento trovato.'
                 else 'Ci sono movimenti con lo stesso importo: da controllare e collegare.' end
  end as perche
from r cross join u;

-- 2) il caricamento XML non legge più ModalitaPagamento
do $$
declare d text;
begin
  d := pg_get_functiondef('public.carica_fattura_xml'::regproc);
  d := replace(d, 'select v_fid, nullif(btrim(x.mp), ''''), ', 'select v_fid, null, ');
  d := replace(d, 'mp text path (public.xp(''ModalitaPagamento'')), ', '');
  execute d;
end $$;
