-- 0245: pagamenti degli stipendi «da confermare» dal 2023 (Excel bonifici 2023-2025): controllo contro gli estratti conto su Drive.
-- Controllo del 17/11/2026: letti per importo tutti i 56 estratti delle cartelle «Estratti conto» (BPM 5462, BPM 5627, BNL 2380, BNL 3192)
-- e «Estratti che non quadrano». Esito: 1 pagamento su 20 ha un riscontro plausibile, 19 non si trovano.
-- Riscontro plausibile: assegno di 984,97 € del 28/06/2024 sul conto BPM 5462 (movimento 11220), uguale al centesimo al pagamento
-- di giugno 2024 (riferimento 1276, partitario 2359). L'estratto non dice a chi è stato pagato l'assegno e non c'è una copia: resta «da confermare».
-- Gli estratti BPM 5627 finiscono al 31/12/2023; per la BNL non ci sono estratti 2023-2025 leggibili.
-- Solo update e insert ... where not exists. Nessuna parola di cancellazione.

update public.pagamenti_riferimenti
set movimento_id = 11220,
    fonti = fonti || '; assegno 984,97 del 28/06/2024 sull''estratto BPM 5462 (stesso importo, nessun nome sull''estratto)',
    nota = coalesce(nota, '') || ' [0245] riscontro probabile: assegno n. 0208768067 del 28/06/2024, movimento 11220; beneficiario non scritto sull''estratto, da confermare con il titolare.'
where id = 1276 and movimento_id is null;

update public.partitario_stipendi
set movimento_id = 11220,
    nota = coalesce(nota, '') || ' [0245] riscontro probabile: assegno del 28/06/2024 sul conto BPM 5462 (stesso importo); da confermare.'
where id = 2359 and movimento_id is null
  and not exists (select 1 from public.partitario_stipendi x where x.movimento_id = 11220);

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-23',
  'Bonifici degli stipendi senza estratto conto: 19 pagamenti dell''Excel (2023-2025)',
  'Ho cercato questi 19 pagamenti in tutti gli estratti conto su Drive (BPM 5462, BPM 5627, BNL) e non li ho trovati. '
  || 'Gli estratti BPM 5462 coprono tutti i trimestri 2023 e 2024: non sono lì. L''estratto BPM 5627 su Drive finisce al 31/12/2023 e per la BNL non ci sono estratti 2023-2025. '
  || 'Servono: estratti 2024 e 2025 del conto BPM 5627 e della BNL (anche del 2023 per la BNL), oppure dimmi da quale conto o in quale altro modo (cassa, contanti) sono stati pagati. '
  || 'Elenco (data = fine del mese di competenza): '
  || 'Taiano 110,00 (13/04/2023); D''Alma 4,88 (06/2023); Carotenuto 251,00 (07/2023); Solla 1.300,00 (10/2023); Chakir 1.338,00 (12/2023); Segreto 156,89 (12/2023); Vespa 11,60 (12/2023); '
  || 'Guarino 889,00, Moscato 57,00, Parisi 477,00 e Solla 795,76 (tutti del 05/02/2024, competenza 12/2023); Valerio 1.835,00 e Chakir 1.237,00 (02/2024); Posligua 126,34 (03/2024); '
  || 'Solla 731,00 (05/2024); Parisi 1.263,00 e Vespa 1.388,00 (06/2024); Valerio 954,29 (09/2024); Ariante 1,00 (02/2025). '
  || 'Controllati e scartati: il bonifico di 1.263,00 del 06/03/2024 e i due di 1.300,00 dell''ottobre-novembre 2023 sono già di altri dipendenti.',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Bonifici degli stipendi senza estratto conto: 19 pagamenti%');

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-23',
  'Assegno di 984,97 € del 28/06/2024: è lo stipendio di giugno 2024 di Solla?',
  'Sul conto BPM 5462 c''è l''assegno n. 0208768067 del 28/06/2024 di 984,97 €, uguale al centesimo al pagamento di giugno 2024 di Solla nell''Excel dei bonifici. '
  || 'L''estratto non dice a chi è stato pagato e non ho trovato la copia dell''assegno. L''ho collegato come «da confermare». Confermi che è di Solla? Se hai la copia dell''assegno, caricala in Drive.',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Assegno di 984,97%');
