-- 0238: dicembre 2018, letti sui due libri unici caricati dal titolare (15/01/2019: buste mensili, 15 pagine; 16/01/2019: tredicesime, 12 pagine).
-- (1) Mauro: la busta mensile di dicembre 2018 esiste (netto 1.337, cessazione 27/12/2018). La nota precedente («probabilmente non ha lavorato») era sbagliata.
insert into public.cedolini_storici_drive (dipendente, anno, mese, tipo, netto, copie, nota, stato_confronto, dipendente_nuovo) values
 ('MAURO MARIANO', 2018, 12, 'mensile', 1337.00, 1, '[0238] busta mensile dicembre 2018 letta sul libro unico del 15/01/2019: lordo 2.713,74, cessazione 27/12/2018', 'nuovo', false);
update public.cedolini_storici_drive set nota = replace(nota, 'busta mensile di dicembre assente: il titolare dice che probabilmente a dicembre non ha lavorato', 'la busta mensile di dicembre 2018 esiste (netto 1.337, riga a parte)') where dipendente = 'MAURO MARIANO' and anno = 2018 and mese = 12 and tipo = 'fine rapporto';
-- (2) Vincenzo e Valerio Ceraldi: dicembre 2018 ha due fogli per ciascuno (1/2 e 2/2): il netto del mese è la somma.
update public.cedolini_storici_drive set netto = 805.00, nota = coalesce(nota,'') || ' | [0238] due fogli dello stesso mese: 620 + 185 = 805' where dipendente = 'CERALDI VINCENZO' and anno = 2018 and mese = 12 and tipo = 'mensile';
update public.cedolini_storici_drive set netto = 755.00, nota = coalesce(nota,'') || ' | [0238] due fogli dello stesso mese: 569 + 186 = 755' where dipendente = 'CERALDI VALERIO' and anno = 2018 and mese = 12 and tipo = 'mensile';
-- (3) tredicesime dicembre 2018 che mancavano
insert into public.cedolini_storici_drive (dipendente, anno, mese, tipo, netto, copie, nota, stato_confronto, dipendente_nuovo)
select d, 2018, 12, 'tredicesima', n, 1, '[0238] tredicesima dicembre 2018 letta sul libro unico del 16/01/2019', 'nuovo', false
from (values ('VESPA VINCENZO',1104.00),('MOSCATO EMANUELE',1063.00),('DIAS MAHATHELGE KRIS',612.00),('CERALDI VINCENZO',713.00),('CERALDI VALERIO',713.00),('CAROTENUTO ANTONELLA',446.00),('CAPEZZUTO ALESSANDRO',453.00),('ARIANTE MARCELLA',507.00)) v(d,n);
