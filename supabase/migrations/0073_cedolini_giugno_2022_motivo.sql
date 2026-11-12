-- Cedolini di giugno 2022 da verificare: il motivo delle quattordicesime non afferma una copia, che non è verificata.
update public.documenti set motivo = 'da verificare: quattordicesima di giugno 2022 (stampata il 20/06/22)'
where categoria = 'Da verificare' and motivo like '%copia di un cedolino già visto';
