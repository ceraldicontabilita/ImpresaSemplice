-- Riconcilia la stessa ciambella mini 22 g acquistata da due fornitori.
-- La descrizione Vandemoortele riporta «22G 2.64KG», coincidente con il listino
-- Acquaviva verificato: 120 x 22 g. Si riusa il nome canonico già associato.
UPDATE public.articoli_fornitore af_v
SET nome_nostro_id = af_a.nome_nostro_id,
    unita_conversione = 'KAR',
    massa_per_unita_g = 2640,
    pezzi_per_unita = 120,
    stato_conversione = 'documentata',
    fonte_conversione = 'Descrizione fattura/listino Vandemoortele: AQV CMBLL MINI SUGARED 22G 2.64KG; formato coerente con CI0012-1 Acquaviva (120 x 22 g).'
FROM public.soggetti s_v,
     public.soggetti s_a,
     public.articoli_fornitore af_a
WHERE af_v.soggetto_id = s_v.id
  AND s_v.denominazione = 'VANDEMOORTELE EUROPE NV,           (SEDE SECONDARIA ITALIA)'
  AND af_v.chiave = 'AQV CMBLL MINI SUGARED 22G 2.64KG'
  AND af_a.soggetto_id = s_a.id
  AND s_a.denominazione = 'Dolciaria Acquaviva S.p.A.'
  AND af_a.chiave = 'CIAMBELLA MINI ZUCCHERATA G. 22/25'
  AND af_a.nome_nostro_id IS NOT NULL;

COMMENT ON COLUMN public.articoli_fornitore.unita_conversione IS
  'Unità di acquisto alla quale si riferiscono massa/pezzi/volume documentati; esempio CF o KAR.';
