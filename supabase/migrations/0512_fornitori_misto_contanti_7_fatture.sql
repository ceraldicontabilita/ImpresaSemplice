-- 0512: 7 fatture fornitori «miste» pagate in contanti (risposta del titolare 20/11/2026 «sì, tutte e 7»; l'app «Fatture Ceraldi» segna contanti).
-- Di Vincenzo Group 1/11719, Me.Pa. 164527, Saima 1/1557, Top Spina 1559/01, Vandemoortele 8528031956, 8528032070, 8528032430.
-- Stesso schema delle altre fatture pagate in contanti (prima_nota registro «cassa», esito «dichiarato»). Nessun drop, nessuna cancellazione.
insert into public.prima_nota (registro, data, importo, fattura_id, riferimento, metodo, esito, nota, fonte)
select 'cassa', c.data, -c.dovuto, c.id, '', 'contanti', 'dichiarato',
  'pagata in contanti: risposta del titolare 20/11/2026 («sì, tutte e 7»), l''app Fatture Ceraldi segna contanti per la fattura ' || c.numero,
  'backup app Fatture Ceraldi del 20/11/2026 e risposta del titolare'
from public.fatture_pagamento_controllo c
where c.stato = 'misto_da_decidere' and c.id in ('ba9386ae-9159-463b-963a-2fb67a98e119','bc1429f2-878c-4f87-a773-53ff91da915d','f979000c-0782-472c-8351-316e9852ea97','da7fff03-c7cd-49ac-b4e0-e8a4ed27014d','5d5bf42e-64b3-4838-9fd2-c18717811b14','aab2c852-cd91-4ca0-9d2b-698547265aa2','602b3071-8ce4-4100-ba15-baf68894f03e');

update public.promemoria_titolare
set dettaglio = dettaglio || E'\n\nAGGIORNAMENTO del 20/11/2026 (contanti): 7 fatture segnate pagate in contanti su risposta del titolare (Di Vincenzo Group 1/11719, Me.Pa. 164527, Saima 1/1557, Top Spina 1559/01, Vandemoortele 8528031956, 8528032070, 8528032430). Restano «misto da decidere» 10 fatture.'
where argomento like 'Fornitori: 24 fatture con pagamento «misto» da decidere%' and dettaglio not like '%AGGIORNAMENTO del 20/11/2026 (contanti)%';
