-- 0246: pagamenti degli stipendi «da confermare» dal 2023 cercati negli avvisi della banca in Gmail (17/11/2026).
-- Fonte: avvisi «Info Bonifico YouBusiness Web» (mittente no.reply.info.bonifico@tecmarketservizi.it), conversazione del 05/02/2024.
-- Ogni avviso dice «Autorizzata distinta di 1 bonifico per totale euro X su Banca 05034 a favore di: NOME (data ora)».
-- Trovati 7 dei 19 pagamenti senza estratto conto (6 bonifici singoli + 1 pagato in due bonifici: 1.138,00 + 200,00 = 1.338,00).
-- L'avviso non scrive il numero del conto: l'estratto non è nel conto BPM 5462 (tutti i trimestri 2024 letti), quindi probabilmente
-- è l'altro conto BPM (5627), di cui mancano gli estratti 2024; resta un'ipotesi e non va scritta come fatto.
-- Date: per 3 righe la data dell'Excel era la fine del mese di competenza; si usa la data vera del bonifico (05/02/2024).
-- Restano 12 pagamenti non trovati né negli estratti né in Gmail: si aggiorna il promemoria 45.
-- Solo update. Nessuna parola di cancellazione.

with avvisi(rif_id, part_id, ora, gmail_id, nota_extra) as (
  values
    (1264, 2347, '2024-02-05 09:56', '18d787bfe888c657', 'Pagato con due bonifici: 1.138,00 (ore 09:56) + 200,00 (ore 09:59, avviso 18d7880ca17734d9).'),
    (1265, 2348, '2024-02-05 10:02', '18d7881345c5ffed', null),
    (1266, 2349, '2024-02-05 09:37', '18d786c2ed0d642d', null),
    (1267, 2350, '2024-02-05 09:42', '18d78712514bdd39', null),
    (1269, 2352, '2024-02-05 09:44', '18d78712f08e1253', null),
    (1270, 2353, '2024-02-05 09:40', '18d7871293a55ad3', null),
    (1271, 2354, '2024-02-05 10:17', '18d789036c458423', null)
)
update public.pagamenti_riferimenti r
set certezza = 'certo',
    data = date '2024-02-05',
    avviso_banca = a.ora,
    avviso_gmail_id = a.gmail_id,
    fonti = 'avviso della banca (Gmail), senza estratto conto',
    nota = coalesce(r.nota, '') || ' [0246] trovato in Gmail: avviso «Autorizzata distinta» del 05/02/2024, stesso nome e stesso importo, su Banca 05034 (numero del conto non scritto; estratti BPM 5627 del 2024 mancanti).'
           || coalesce(' ' || a.nota_extra, '')
from avvisi a
where r.id = a.rif_id and r.partitario_id = a.part_id and r.certezza = 'da confermare';

update public.partitario_stipendi p
set data = date '2024-02-05',
    nota = coalesce(p.nota, '') || ' [0246] data del bonifico dall''avviso della banca in Gmail (05/02/2024); certo, senza estratto conto.'
where p.id in (2347, 2348, 2349, 2350, 2352, 2353, 2354)
  and exists (select 1 from public.pagamenti_riferimenti r where r.partitario_id = p.id and r.certezza = 'certo' and r.nota like '%[0246]%');

update public.promemoria_titolare
set argomento = 'Bonifici degli stipendi senza estratto conto né avviso: 12 pagamenti dell''Excel (2023-2025)',
    dettaglio = 'Ho cercato questi 12 pagamenti negli estratti conto su Drive e negli avvisi della banca in Gmail: non ci sono. '
  || 'Altri 7 dell''Excel li ho trovati negli avvisi del 05/02/2024 e li ho segnati certi. '
  || 'Gli estratti BPM 5462 coprono tutti i trimestri 2023 e 2024: non sono lì. L''estratto BPM 5627 su Drive finisce al 31/12/2023 e per la BNL non ci sono estratti 2023-2025. '
  || 'Servono: estratti 2024 e 2025 del conto BPM 5627 e della BNL (anche del 2023 per la BNL), oppure dimmi da quale conto o in quale altro modo (cassa, contanti, assegno) sono stati pagati. '
  || 'Elenco: Taiano 110,00 (13/04/2023); D''Alma 4,88 (06/2023); Carotenuto 251,00 (07/2023); Solla 1.300,00 (10/2023: negli avvisi di ottobre 2023 Solla ha 1.000,00); Segreto 156,89 (12/2023); '
  || 'Chakir 1.237,00 (02/2024); Posligua 126,34 (03/2024); Solla 731,00 (05/2024); Parisi 1.263,00 e Vespa 1.388,00 (06/2024); Valerio 954,29 (09/2024); Ariante 1,00 (02/2025: importo simbolico). '
  || 'Controllati e scartati: il bonifico di 1.263,00 del 06/03/2024 e i due di 1.300,00 dell''ottobre 2023 sono già di altri dipendenti.'
where argomento like 'Bonifici degli stipendi senza estratto conto: 19 pagamenti%';
