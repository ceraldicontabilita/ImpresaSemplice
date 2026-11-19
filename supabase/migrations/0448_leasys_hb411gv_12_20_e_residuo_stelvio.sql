-- 0448: Leasys HB411GV, secondo controllo (19/11/2026).
-- 1) Il «residuo di 89,10 € della fattura 202511784332» non è di una targa incerta: l'XML della fattura (920,88 €) ha solo righe
--    della Stelvio GG782PN (canone locazione 589,25 + canone servizio 165,57 + IVA 166,06). È tutta della GG782PN.
-- 2) L'addebito SDD del 02/11/2026 (1.131,68 €) = 1.119,48 (un canone) + 12,20. L'unica fattura da 12,20 € non ancora pagata è la
--    202611517398 del 28/09/2026 (scadenza 31/10): collegata in banca per 12,20 €. Resta da sapere quale canone sono i 1.119,48.
-- Nessuna cancellazione. Il collegamento si ritira con banca_scollega().

insert into public.banca_collegamenti (fonte, movimento_id, fattura_id, importo, esito, motivo)
select 'banca', 13409, f.id, 12.20, 'automatico',
       'Parte dell''addebito SDD Leasys del 02/11/2026 (1.131,68 € = canone 1.119,48 + 12,20): l''unica fattura da 12,20 € non ancora pagata è la 0000202611517398 del 28/09/2026 (scadenza 31/10). La banca non cita la fattura: da confermare con Leasys (19/11/2026)'
from public.fatture f
where f.numero = '0000202611517398' and f.verso = 'ricevuta'
  and exists (select 1 from public.movimenti_banca m where m.id = 13409 and m.importo = -1131.68)
  and not exists (select 1 from public.banca_collegamenti c where c.fattura_id = f.id and c.annullato_il is null);

update public.noleggi_pagamenti
   set nota = nota || ' [19/11/2026, sera] I 12,20 € sono collegati in banca alla fattura 202611517398; i 1.119,48 € sono un canone di mese non identificato (luglio, agosto, ottobre o novembre): lo dirà Leasys.'
 where movimento_id = 13409 and nota not like '%12,20 € sono collegati in banca%';

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Leasys HB411GV: secondo controllo (19/11/2026)',
$t$Cose chiarite oggi:
- Il «residuo di 89,10 €» della fattura 0000202511784332 non riguarda la HB411GV: l'XML della fattura (920,88 €) ha solo righe della Stelvio GG782PN. Ho tolto questa domanda dalla bozza per Leasys.
- Dell'addebito del 02/11/2026 (1.131,68 €), 12,20 € pagano la fattura 0000202611517398 del 28/09 (collegata in banca, da confermare con Leasys). Gli altri 1.119,48 € sono un canone: non si sa di quale mese.
Fatture della HB411GV: 17, 11.685,00 €. Dopo l'addebito restano da pagare 3 dei 4 canoni di luglio, agosto, ottobre e novembre (3 × 1.119,48 = 3.358,44 €) più la fattura 156,60 € del 13/10 (scade il 30/11). Manca in archivio il canone di settembre.
La bozza per Leasys (cc avvocato Limone) è pronta e NON è stata inviata.
Domande: (1) invio la bozza? (2) i canoni di luglio-novembre sono da pagare, o l'avvocato ha trattato altro con Leasys/Fides?$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Leasys HB411GV: secondo controllo%');
