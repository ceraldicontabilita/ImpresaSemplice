-- PEC personale trovata tra i documenti TARI, spostata nei file personali (titolare, 19/11/2026)
-- Solo dati, già applicati sul database. Documento f2561767-2873-4bce-8962-87fad7a34181.
-- Letto il testo: PEC del 31/01/2023 di una persona al Comune di Napoli per un immobile suo, non della società.
update public.documenti set categoria = 'File personali - altri intestatari',
  sottotipo = 'PEC personale al Comune di Napoli (TARI): richiesta di esclusione dal pagamento per un immobile di proprietà di una persona, non della società'
 where id = 'f2561767-2873-4bce-8962-87fad7a34181' and categoria = 'TARI';
update public.censimento_contenuto set tipo_contenuto = 'PEC personale al Comune di Napoli (TARI di un immobile personale)',
  cartella = '95 File personali/Ceraldi Valerio',
  nome_nuovo = 'PEC 2023-01-31 - Valerio Ceraldi al Comune di Napoli - TARI, richiesta di esclusione dal pagamento per immobile personale [a8e81f].pdf',
  data_documento = '2023-01-31', coerente = true, nota = 'documento personale: letto il testo',
  categoria_vista = 'File personali - altri intestatari', approvato_il = now()
 where documento_id = 'f2561767-2873-4bce-8962-87fad7a34181' and cartella <> '95 File personali/Ceraldi Valerio';
