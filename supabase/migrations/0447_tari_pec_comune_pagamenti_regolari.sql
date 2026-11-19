-- TARI 2014-2018: la risposta del Comune di Napoli trovata nella casella Gmail (titolare, 19/11/2026).
-- PEC dell'ufficio TARI del 29/04/2025, «RE: Richiesta posizione codice contribuente 1917342»:
-- «in allegato il saldo 2024 dovuto. I pagamenti delle precedenti annualità sono regolari».
-- Solo dati, già applicati sul database:
--   * promemoria 76 chiuso con la risposta;
--   * i 5 F24 del Comune del 2019 (TARI 2014-2018) non contano più come dovuto nella pagina Tributi;
--   * sottotipo del documento della busta PEC aggiornato con quello che dice il contenuto.
update public.promemoria_titolare set stato = 'chiuso', dettaglio = dettaglio || ' RISPOSTA TROVATA (19/11/2026, notte): letta nella casella Gmail la PEC del Comune di Napoli, ufficio TARI, del 29/04/2025 ore 15:21, «RE: Richiesta posizione codice contribuente 1917342», firmata dalla Dirigente. Testo: «in allegato il saldo 2024 dovuto. I pagamenti delle precedenti annualità sono regolari». Allegato: avviso di pagamento TARI saldo 2024 prot. 201932/116305 del 04/03/2025 (già in archivio). Quindi per il Comune, al 29/04/2025, non c''è niente da pagare per gli anni prima del 2024: i 5 F24 del 2019 non sono un debito aperto. Promemoria chiuso.'
 where argomento like 'TARI 2014-2018 Comune di Napoli: i 5 F24%' and dettaglio not like '%RISPOSTA TROVATA%';

update public.f24_modelli m
   set non_da_pagare = 'TARI ' || (select min(r.anno) from public.f24_modelli_righe r where r.modello_id = m.id and r.codice = '3944') || ': F24 del Comune di Napoli del 2019 (residuo dopo l''autotutela). Il Comune ha scritto per PEC il 29/04/2025 che i pagamenti delle annualità precedenti al 2024 sono regolari: non è un debito aperto.'
 where m.documento_id in ('c6bbd556-db98-422a-ad3c-aac974b4b00a','22b05b3b-7371-498f-8977-0bea0a87b7af','02dd4840-4a33-41ee-be29-d0e06976b5ec','8c226f82-2c49-4f70-bae7-c0633fbb4af2','ead3a6f1-f171-45db-997b-6e505ee2bbc5')
   and m.non_da_pagare is null;

update public.documenti set sottotipo = 'PEC del Comune di Napoli (ufficio TARI) del 29/04/2025: «i pagamenti delle precedenti annualità sono regolari»; in allegato l''avviso del saldo 2024 (contenuto letto dalla casella Gmail, in archivio c''è solo la busta)'
 where id = 'f4db6440-8fc0-49dd-bc2d-1b812ef4e41e';
