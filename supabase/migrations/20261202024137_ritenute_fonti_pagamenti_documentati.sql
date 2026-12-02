-- Aggiorna la scheda delle fonti esistente dopo il nuovo riscontro delle ritenute.
update public.fonti_dati
set arriva_da = 'Fatture XML con ritenuta, movimenti collegati al pagamento del compenso, modelli e quietanze F24 1040.',
    si_legge_da = 'Ritenuta e netto nel contenuto dell’XML. Importi e date dal movimento e dalla quota abbinata. Per SumUp, riferimento e documento di prova in Prima nota. Quietanza per il versato.',
    tabelle = 'fatture, banca_collegamenti, movimenti_banca, banca_verifiche_documentali, prima_nota, prima_nota_prove, movimenti_sumup, f24_righe',
    viste = 'ritenute_fatture, ritenute_mese, tributi_dovuto_versato',
    associazione = 'Il saldo documentato in un solo mese attribuisce la ritenuta della fattura. Per i pagamenti parziali, su più mesi o con fonti discordanti servono la base o la trattenuta della quota. La quietanza 1040 mantiene mese e anno dichiarati.',
    aggiornato_il = now()
where chiave = 'ritenute'
  and associazione = 'La ritenuta di una fattura pagata nel mese si versa con l''F24 entro il 16 del mese dopo; «da pagare» = dovuto − versato.';
