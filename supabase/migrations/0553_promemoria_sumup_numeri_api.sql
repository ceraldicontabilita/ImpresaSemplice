-- 0553: aggiorna il promemoria sui versamenti SumUp (0552) con i versamenti letti dalle API SumUp (tabella sumup_versamenti, tipo PAYOUT), 21/11/2026.
-- Versamenti SumUp (PAYOUT) dalle API: agosto 22.303,18 · settembre 63.809,50 · ottobre 75.827,19 · novembre (fino al 20) 26.467,71 = 188.407,58 €.
-- Giroconti in banca BPM da 13/08 a 16/11 (tutti «bon. da Ceraldi Group srl giroconto», solo due con la parola SumUp/Mastercard SumUp): 90.000 €.
-- Differenza: circa 98.400 €. Ipotesi, da verificare: i versamenti vanno sul conto SumUp (il giroconto dice «da SumUp a conto BPM») e il titolare ne gira una parte in banca.
update public.promemoria_titolare
set dettaglio = 'Le API SumUp dicono che SumUp ha versato 22.303 € ad agosto, 63.810 € a settembre, 75.827 € a ottobre e 26.468 € a novembre (fino al 20): in tutto 188.408 €. In banca BPM, da agosto a novembre, ci sono solo giroconti «da Ceraldi Group srl» per 90.000 € (solo due citano SumUp). Mancano circa 98.400 €. Ipotesi: i soldi restano sul conto SumUp e vengono girati in banca a pezzi. Per chiudere serve il saldo del conto SumUp oggi e l''estratto dei bonifici in uscita. Le API non dicono dove vanno i versamenti.'
where argomento = 'SumUp: dove vanno a finire i versamenti?' and stato = 'aperto';
