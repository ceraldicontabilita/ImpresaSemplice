-- 0330: risposta del titolare al promemoria 60 (conto SumUp) e decisioni sulle 103 ricevute Banco BPM e sui File personali. 18/11/2026.
-- Solo aggiornamento del promemoria (nessun dato cancellato). Il lavoro vero è in docs/HANDOFF.md, sezione 6, punto 0a.
update public.promemoria_titolare
   set stato = 'chiuso',
       dettaglio = dettaglio || E'\n\nRISPOSTA DEL TITOLARE (18/11/2026): i bonifici dal conto SumUp vanno inseriti nel partitario (stipendi e altri pagamenti, con il riferimento della ricevuta). Le 103 ricevute Banco BPM che stanno nella categoria POS sono nel posto sbagliato: vanno spostate nella categoria giusta e la cartella su Drive va corretta. I File personali restano nella cartella personale su Drive e non entrano nel gestionale. Lavoro da fare nella chat successiva (HANDOFF, sezione 6, punto 0a).'
 where id = 60 and stato = 'aperto';
