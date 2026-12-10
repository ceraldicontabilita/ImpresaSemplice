-- Flaschenland RE2026-151672: la fattura stampa «Pagamento (Carte, Apple Pay, Google Pay): 26.10.2026 279,70 €».
-- Si registra il metodo letto dall'originale; il collegamento al movimento resta al lettore della carta (estratto Nexi di ottobre).
update public.fatture_estere
   set metodo_letto = 'carta (Carte, Apple Pay, Google Pay), addebito del 26/10/2026 di 279,70 € letto dalla fattura'
 where numero = 'RE2026-151672' and fornitore = 'Flaschenland GmbH' and metodo_letto is null;
