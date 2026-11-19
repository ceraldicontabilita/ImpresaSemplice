-- Revisione dei 23 F24 rimasti fermi (19/11/2026, dopo le letture dell'altra chat). Dati già applicati sul database.
-- Approvati 17 spostamenti confermati dal contenuto (identificati con le prime 8 lettere dell'id del documento):
--   12 quietanze allo sportello 2004-2006 della società, uniche in archivio, da «99 Copie da eliminare/F24 pregressi» a «F24/Quietanze/anno»;
--    4 modelli con il codice fiscale di una persona, dalla cartella dei modelli della società a «95 File personali/F24 modelli/anno»;
--    1 modello della società (tributo 7085, anno 2021) da «Modelli/2022» a «Modelli/2021».
-- Lasciati fermi: 2 modelli nella cartella personale di Michele Ceraldi (sono già tra i file personali);
--   2 modelli del 2004 in «F24 pregressi» senza data letta (uno ha lo stesso importo di una quietanza: probabile doppione).
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v
where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and c.coerente is true
  and left(c.documento_id::text, 8) in ('14b4c5d9','45932ecc','627e68f8','644881db','6c1437a9','6cabc739','8a5de6f1','9b8daded','a1cf6d31','ae2ae5ff','b784fc66','dbfe90b3',
                                        'b589b368','0cafe5c3','a4995ccc','b2afc334','5db5c5a3');
