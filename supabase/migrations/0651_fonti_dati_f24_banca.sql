-- 0651: «Da dove arrivano i dati»: la riga F24 dice come l'addebito in banca si lega all'F24 (legame salvato in f24_movimenti, 0648-0650).
update public.fonti_dati set
  lavori = array_append(array_remove(lavori, 'f24-collega-banca'), 'f24-collega-banca'),
  tabelle = tabelle || ', f24_copie, f24_movimenti',
  viste = viste || ', f24_banca_collegati, f24_banca_movimenti_senza_f24',
  associazione = 'Una quietanza copiata più volte è un solo pagamento (f24_copie, f24_segna_copie ogni giorno). L''addebito in banca («I24 AGENZIA ENTRATE», «F24 TELEMATICO», «19 Imposte e Tasse») si lega all''F24 solo se l''importo è uguale al saldo e la data di incasso è la stessa (entro 5 giorni se la coppia è unica); le coppie dubbie si collegano a mano dalla pagina F24. Il legame è salvato in f24_movimenti (un F24 ↔ un movimento) e si scollega senza cancellare.',
  aggiornato_il = now()
where chiave = 'f24' and not (tabelle like '%f24_movimenti%');
