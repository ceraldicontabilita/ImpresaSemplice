-- Flaschenland RE2026-151672 (279,70 €): pagata dal conto SumUp il 26/10/2026, transazione CO7NQKV7PB
-- (resoconto MFNRDMC4 del 16/11/2026), riscontro del titolare del 10/12/2026. Corregge il metodo letto ieri.
update public.fatture_estere
   set movimento_sumup_codice = 'CO7NQKV7PB',
       pagamento = 'Pagata con carta SumUp, transazione CO7NQKV7PB',
       metodo_letto = 'carta SumUp, addebito del 26/10/2026 di 279,70 €'
 where numero = 'RE2026-151672' and fornitore = 'Flaschenland GmbH';
