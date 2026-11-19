-- Revisione degli 11 documenti di «Riscossione e cartelle» rimasti fermi (19/11/2026).
-- Dati già applicati sul database il 19/11/2026. Letti uno a uno; i giudizi sono in categorie_correzioni con il motivo
-- (motivo che comincia con «letto il 19/11/2026» = categoria cambiata; «confermata leggendo il testo il 19/11/2026» = confermata).
-- Riepilogo:
--   4 cambiati: 1 ricevuta di deposito di un ricorso di Michele Ceraldi -> «File personali - Michele Ceraldi»;
--               2 cartelle di pagamento intestate a una persona -> «File personali - altri intestatari»;
--               1 sentenza di un'altra causa (materiale di studio) -> «Atti legali e contenzioso».
--   7 confermati in «Riscossione e cartelle»: 1 ricorso, 2 copie di un atto di appello, 1 sentenza sul ricorso della società,
--               1 cartella intestata a Ceraldi Group, 2 pagamenti CBILL ad Agenzia delle entrate-Riscossione.
-- I 7 confermati sono stati ricensiti e approvati per lo spostamento nella cartella dell'anno:
select public.censimento_giro(100);
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v
where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and c.coerente is true
  and c.documento_id in (select documento_id from public.censimento_cartelle_riscossione_proposta)
  and v.cartella_attuale like '04 Tributi e contributi/Riscossione e cartelle%'
  and c.cartella like '04 Tributi e contributi/Riscossione e cartelle/%';
