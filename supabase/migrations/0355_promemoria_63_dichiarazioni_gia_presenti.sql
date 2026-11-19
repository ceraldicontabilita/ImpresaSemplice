-- 0355: correzione del promemoria 63 (19/11/2026). Il controllo sul contenuto dei file della cartella delle dichiarazioni ha mostrato che il gestionale
-- ha già IRAP 2008-2016 e 2019-2024, IVA 2003-2005 e 2016-2025, REDDITI/UNICO società di capitali 2003-2024 e le LIPE 2017-2026 (manca il 4° trimestre 2019).
-- I punti 3 e 4 del promemoria dicevano il contrario: riscritti. Nessuna parola di cancellazione.
update public.promemoria_titolare
set dettaglio = regexp_replace(dettaglio, '(^|\n)3\) .*?\n5\) ',
  E'\\13) Dichiarazioni annuali (Cassetto fiscale › Dichiarazioni e ricevute): nel gestionale ci sono già IRAP 2008-2016 e 2019-2024, IVA 2003-2005 e 2016-2025, REDDITI/UNICO società di capitali 2003-2024. Da scaricare: IRAP imposta 2017 e 2018; IRAP e REDDITI SC dell''imposta 2025 (presentate entro il 31/10/2026; riguardano i codici 3812, 3813, 2001, 2002 del 2025); IVA 2006-2015 solo se servono.\n4) LIPE (comunicazioni liquidazioni periodiche IVA): nel gestionale ci sono già tutti i trimestri 2017-2026 tranne il 4° trimestre 2019; il 3° trimestre 2026 va presentato entro il 30/11/2026.\n5) ', 's')
where argomento like 'Documenti da scaricare dal cassetto fiscale%';
