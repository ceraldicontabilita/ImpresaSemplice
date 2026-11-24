-- 0672: decisione del titolare (23/11/2026): gli estratti BNL 3192 (04/2018-09/2019 e 04/2020-06/2021) non si trovano
-- da nessuna parte e vanno chiesti alla banca; nel frattempo la contabilità parte con i dati che ci sono.
update public.promemoria_titolare
   set dettaglio = dettaglio || E'\n\nDecisione del titolare 23/11/2026: gli estratti BNL 3192 di 04/2018-09/2019 e 04/2020-06/2021 non si trovano da nessuna parte e vanno chiesti alla banca. La contabilità parte intanto con i dati che ci sono. Quando arrivano: PDF su Drive (cartella estratti BNL) e collegamento in documenti_posizioni.'
 where id = 41 and dettaglio not like '%Decisione del titolare 23/11/2026%';
