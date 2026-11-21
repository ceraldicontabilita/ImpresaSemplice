-- 0556: i PDF «fatti dal gestionale» (PayPal 0547, Nexi e SumUp 0551) entrano nella struttura del gestionale (richiesta del titolare, 21/11/2026:
-- «non lasciare mai tracce delle cose che non servono, verrebbero lette dal gestionale e duplicate; collega questi passaggi nel gestionale»).
-- 1) cartelle_drive: le tre cartelle create per i PDF generati, sotto «03 Banca e pagamenti».
-- 2) cartella_di_categoria: le tre categorie dei PDF generati puntano alle loro cartelle (prima finivano in «90 Da classificare/PDF» nel censimento).
-- 3) censimento_contenuto: per i 30 PDF già registrati la cartella è quella vera e la nota dice che sono file generati (non sono dati da leggere né da spostare).
-- Pulizia fatta il 21/11/2026 su Drive (cestino, recuperabile 30 giorni): 18 riepiloghi PayPal «da API» e 3 vecchi PDF SumUp, tutti fatti da me e sostituiti.
-- Le righe di paypal_estratti dei 18 riepiloghi restano (non si cancella dal database), sono nascoste dalla vista Estratti (categoria «Da eliminare - Estratti PayPal doppi»)
-- e non entrano in nessun calcolo (saldo nullo).
insert into public.cartelle_drive (percorso, drive_id)
select v.p, v.d from (values
  ('03 Banca e pagamenti/Estratti PayPal', '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR'),
  ('03 Banca e pagamenti/Estratti carte Nexi (con documenti)', '1ySj5xWzRXm55M38se6z5-7wLWBIRxWeQ'),
  ('03 Banca e pagamenti/Estratti SumUp (con accrediti)', '1N8DWYU917q-unrqUAe5yAGIqFvfUGKoo')) v(p, d)
where not exists (select 1 from public.cartelle_drive c where c.percorso = v.p);

create or replace function public.cartella_di_categoria(c text, anno integer)
returns text language sql immutable set search_path = '' as $f$
  select case
    when c is null then null
    when c = 'Copia di cortesia' then '99 Copie da eliminare/Fatture di cortesia'
    when c like 'Da eliminare - %' then '99 Copie da eliminare/' || substr(c, 16)
    when c = 'File personali - altri intestatari' then '95 File personali'
    when c like 'File personali - %' then '95 File personali/' || substr(c, 18)
    when c = 'altro' then '90 Da classificare/PDF'
    when c like 'Personale - %' then '05 Personale/' || upper(substr(c, 13, 1)) || substr(c, 14)
    else case c
      when 'Banca - bonifici e contabili' then '03 Banca e pagamenti/Bonifici e contabili'
      when 'Banca - conto anticipi' then '03 Banca e pagamenti/Conto anticipi'
      when 'Banca - liste movimenti' then '03 Banca e pagamenti/Liste movimenti'
      when 'Carte di credito' then '03 Banca e pagamenti/Carte di credito'
      when 'Finanziamenti e mutui' then '03 Banca e pagamenti/Finanziamenti e mutui'
      when 'PagoPA' then '03 Banca e pagamenti/PagoPA'
      when 'POS e pagamenti elettronici' then '03 Banca e pagamenti/POS e pagamenti elettronici'
      when 'Fatture estere' then '01 Fatture/Estere/' || coalesce(anno::text, 'senza anno')
      when 'F24' then '04 Tributi e contributi/Varie'
      when 'F24 - ricevute Entratel' then '04 Tributi e contributi/F24/Ricevute Entratel'
      when 'F24 - elenchi del Cassetto fiscale' then '04 Tributi e contributi/F24/Elenchi Cassetto fiscale'
      when 'INPS DM10' then '04 Tributi e contributi/INPS/DM10/' || coalesce(anno::text, 'senza anno')
      when 'INPS - comunicazioni' then '04 Tributi e contributi/INPS/Comunicazioni'
      when 'INPS - dilazioni' then '04 Tributi e contributi/INPS/Dilazioni'
      when 'INPS - regolarità contributiva' then '04 Tributi e contributi/INPS/Regolarità contributiva'
      when 'Riscossione e cartelle' then '04 Tributi e contributi/Riscossione e cartelle/' || coalesce(anno::text, 'senza anno')
      when 'Verbali e sanzioni' then '04 Tributi e contributi/Verbali e sanzioni'
      when 'Avvisi bonari e comunicazioni AdE' then '04 Tributi e contributi/Avvisi bonari e AdE'
      when 'Dichiarazioni fiscali' then '04 Tributi e contributi/Dichiarazioni/Altre dichiarazioni'
      when 'Fornitori - estratti conto' then '06 Fornitori/Estratti conto'
      when 'Fornitori - solleciti e interessi' then '06 Fornitori/Solleciti e interessi'
      when 'Acquisti online - ricevute' then '06 Fornitori/Acquisti online'
      when 'Camera di Commercio' then '07 Società/Camera di Commercio'
      when 'PEC e comunicazioni' then '07 Società/PEC e comunicazioni'
      when 'Utenze' then '07 Società/Utenze'
      when 'Auto e noleggio' then '07 Società/Auto e noleggio'
      when 'Contabilità - registri' then '07 Società/Contabilità/Registri'
      when 'Contabilità - schede contabili' then '07 Società/Contabilità/Schede contabili'
      when 'HACCP - temperature' then '08 Laboratorio/HACCP temperature'
      when 'Lotti - schede tecniche' then '08 Laboratorio/Schede tecniche Lotti'
      when 'Fatture - copie di cortesia senza XML' then '01 Fatture/Copie di cortesia senza XML'
      when 'Fatture - metadati SdI' then '99 Copie da eliminare/File metadato'
      when 'Assicurazioni' then '07 Società/Assicurazioni'
      when 'Ordini e preventivi' then '06 Fornitori/Ordini e preventivi'
      when 'Bolle di consegna' then '06 Fornitori/Bolle di consegna'
      when 'Atti societari' then '07 Società/Atti societari'
      when 'TARI' then '04 Tributi e contributi/TARI'
      when 'Tributi locali - COSAP' then '04 Tributi e contributi/Varie'
      when 'Tributi locali - IMU' then '04 Tributi e contributi/Varie'
      when 'INAIL - comunicazioni' then '04 Tributi e contributi/Varie'
      when 'PayPal - estratti' then '03 Banca e pagamenti/POS e pagamenti elettronici'
      when 'PayPal - estratti con fatture' then '03 Banca e pagamenti/Estratti PayPal'
      when 'Carte - estratti con documenti' then '03 Banca e pagamenti/Estratti carte Nexi (con documenti)'
      when 'SumUp - resoconti con accrediti' then '03 Banca e pagamenti/Estratti SumUp (con accrediti)'
      when 'Bollettini e avvisi di pagamento' then '03 Banca e pagamenti/PagoPA'
      when 'Banca - comunicazioni' then '07 Società/PEC e comunicazioni'
      when 'Edilizia e lavori' then '07 Società/Edilizia e lavori'
      when 'Autorizzazioni e permessi' then '07 Società/Autorizzazioni e contratti'
      when 'Contratti di locazione' then '07 Società/Autorizzazioni e contratti'
      when 'Sicurezza e igiene - Covid' then '08 Laboratorio/HACCP igiene e disinfestazione'
      when 'HACCP - disinfestazione' then '08 Laboratorio/HACCP igiene e disinfestazione'
      when 'Fondo nuove competenze' then '05 Personale/Formazione'
      when 'Formazione 4.0' then '05 Personale/Formazione'
      when 'Tirocini' then '05 Personale/Tirocini'
      else '90 Da classificare/PDF' end
  end $f$;

update public.censimento_contenuto c
set cartella = public.cartella_di_categoria(d.categoria, d.anno_riferimento),
    nota = 'file generato dal gestionale (PDF mensile): già nella cartella giusta, non è un dato da leggere e non va spostato'
from public.documenti d
where d.id = c.documento_id
  and (d.categoria like 'PayPal - estratti con fatture%' or d.categoria like 'Carte - estratti con documenti%' or d.categoria like 'SumUp - resoconti con accrediti%');
