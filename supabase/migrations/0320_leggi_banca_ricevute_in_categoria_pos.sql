-- 0320: il lettore della banca legge anche le ricevute di bonifico Banco BPM finite nella categoria «POS e pagamenti elettronici».
-- Solo il perimetro cambia (per testo, mai per nome del file): la categoria dei documenti NON viene toccata.
-- Effetto (18/11/2026): +103 ricevute Banco BPM per beneficiario (entrate 04/2023-08/2026, circa 9.700 euro), tutte complete,
-- nessuna gia presente in «Banca - …» con lo stesso codice MB.
-- Applicata sul database con questa stessa istruzione (modifica della funzione esistente leggi_banca).
do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.leggi_banca(integer)'::regprocedure);
  d := replace(d, $a$where d.categoria in ('Banca - bonifici e contabili', 'Banca - liste movimenti', 'Banca - conto anticipi')$a$,
    $b$where (d.categoria in ('Banca - bonifici e contabili', 'Banca - liste movimenti', 'Banca - conto anticipi')
           or (d.categoria = 'POS e pagamenti elettronici'
               and (d.motivo ilike '%tipo da riconoscere%' or exists (select 1 from public.banca_documenti_letti q where q.documento_id = d.id))
               and regexp_replace(t.testo, '\s+', ' ', 'g') ~ '^((BONIFICO:? )?RICEVUTA PER (ORDINANTE|BENEFICIARIO)|DATA \d\d/\d\d/\d{4} RIF\. INTERNO)'))$b$);
  execute d;
end $mig$;
