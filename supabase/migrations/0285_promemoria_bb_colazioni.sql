-- 0285 · Promemoria per il titolare sul B&B (17/11/2026): cose del vecchio gestionale che non si portano senza una sua decisione.
-- Solo insert ... where not exists. Nessuna parola di cancellazione.

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-24', v.argomento, v.dettaglio, 'aperto'
from (values
  ('B&B: link per le recensioni degli ospiti',
   'Nella pagina dell''ospite (ospite.html) a colazione fatta compare «Scrivi una recensione» solo se imposti il link. Mi dai il link «Scrivi una recensione» della scheda Google del bar? Lo inserisci in B&B › Impostazioni (o in Pagine dell''ospite). Il vecchio gestionale inviava anche inviti per WhatsApp con il consenso dell''ospite: lo vuoi? Senza il tuo sì non lo costruisco.'),
  ('B&B: servizio al tavolo per camera',
   'Nel vecchio gestionale ogni camera poteva avere il «servizio al tavolo» con una maggiorazione sul prezzo. Nel nuovo le camere ci sono (B&B › Camere) ma senza maggiorazione. La vuoi? Se sì: quanto costa e chi la paga (l''albergo dal credito o l''ospite al banco)?'),
  ('B&B: allergie e intolleranze per camera',
   'Nel vecchio gestionale l''albergatore poteva segnare allergie o intolleranze di una camera, come nota di attenzione. Nel nuovo la pagina dell''ospite mostra gli allergeni dei prodotti scelti (solo se confermati). Vuoi anche la nota per camera, e che il banco la veda quando legge il QR?'),
  ('B&B: avvisi al bar quando un albergatore ordina',
   'Nel vecchio gestionale al bar arrivava un avviso (Telegram) quando un albergatore creava QR o ordinava prodotti. Nel nuovo l''albergatore riceve gli avvisi, il bar no. Vuoi un avviso? Su quale canale: Telegram, WhatsApp o email? Per Telegram o WhatsApp serve un tuo accesso, che non posso creare io.'),
  ('B&B: sospendere una struttura e fatture delle ricariche',
   '1) Nel vecchio gestionale una struttura si poteva disattivare (senza cancellarla): niente nuovi QR né letture. Nel nuovo non c''è. La vuoi? 2) Fattura o scontrino della ricarica: la regola è ancora in attesa della commercialista (buono multiuso o monouso?). Appena risponde costruisco l''elenco «fatture da emettere» per ricarica, come nel vecchio gestionale. Nel frattempo B&B › Incassi mostra le ricariche mese per mese.')
) as v(argomento, dettaglio)
where not exists (select 1 from public.promemoria_titolare p where p.argomento = v.argomento);
