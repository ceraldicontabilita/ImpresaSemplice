-- Bonifici BPM del 17/11/2024 in favore dei dipendenti, dalle ricevute caricate nel Drive (non ancora negli estratti).
-- Causale: "acconto stipendio". Il 18/11/2024 del vecchio partitario (2.000 € cumulativi) corrisponde a questi due.
-- I bonifici del 02/12/2024 (1.500 € a Valerio e 1.500 € a Vincenzo) sono gia' in movimenti_banca (ids 11696 e 11695): non duplicati.
-- Nessuna riga cancellata.

insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, nota)
values
  ('CERALDI VALERIO', date '2024-11-17', 'acconto', 'bonifico 17/11/2024 BPM (ricevuta)', 1000.00,
   'ricevuta BPM, stato Confermata; causale acconto stipendio; non ancora negli estratti'),
  ('CERALDI VINCENZO', date '2024-11-17', 'acconto', 'bonifico 17/11/2024 BPM (ricevuta)', 1000.00,
   'ricevuta BPM, stato Autorizzata (non Confermata): verificare in home banking; causale acconto stipendio; non ancora negli estratti');
