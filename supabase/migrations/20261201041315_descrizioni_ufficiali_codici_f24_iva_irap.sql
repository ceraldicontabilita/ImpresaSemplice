-- Denominazioni dal catalogo dei codici tributo dell'Agenzia delle Entrate.
-- ISA IVA: https://www1.agenziaentrate.gov.it/servizi/codici/ricerca/SezioneErario.php?CT=6494&Ord=2178&Q1=&Q2=&Q3=IVA&Q4=Tutte
-- IVA: https://www1.agenziaentrate.gov.it/servizi/codici/ricerca/MenuQ4.php?Q1=Tutte&Q2=PER+RAVVEDIMENTO+OPEROSO&Q3=IVA
-- IRAP: https://www1.agenziaentrate.gov.it/servizi/codici/ricerca/elencoTributi.php?Q1=Tutte&Q2=Tutte&Q3=IRAP
update public.codici_tributo as c
set descrizione_ade = fonte.descrizione
from (values
  ('6494', 'ISA - Indici sintetici di affidabilità fiscale integrazione IVA'),
  ('8904', 'Sanzione pecuniaria IVA'),
  ('1991', 'Interessi sul ravvedimento IVA - art. 13 D.Lgs. n. 472 del 18/12/1997, ris. n. 109/E del 22/05/2007'),
  ('3800', 'Imposta regionale sulle attività produttive saldo'),
  ('3812', 'IRAP acconto prima rata'),
  ('3813', 'IRAP acconto seconda rata o acconto in unica soluzione'),
  ('8907', 'Sanzione pecuniaria IRAP'),
  ('1993', 'Interessi sul ravvedimento IRAP - art. 13 D.Lgs. n. 472 del 18/12/1997, ris. n. 109/E del 22/05/2007')
) as fonte(codice, descrizione)
where c.tipo = 'codice_tributo'
  and c.codice = fonte.codice
  and c.descrizione_ade is distinct from fonte.descrizione;
