-- 0368: promemoria 66 per il titolare, «Codici delle stampe di presenza dello studio paghe» (19/11/2026).
-- Già inserito sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select '2026-11-21', 'Codici delle stampe di presenza dello studio paghe: che cosa significano? (19/11/2026)', $d$Nelle 333 stampe di controllo dello studio paghe (una per persona e mese) ogni giorno può avere un codice. Il significato non è scritto nei documenti, quindi non lo invento. Codici trovati, con quante volte compaiono: AI (circa 1.680), AH (circa 1.040), FE (circa 380), RL (circa 60), PN (7), MO (4), PL (3).
Probabili: FE = ferie, RL = ROL (da confermare). Da spiegare: AI, AH, PN, MO, PL.
Dove rispondere: HR › Collaboratori e paghe: persone › Foglio presenze › scheda «Codici dello studio»: scegli il significato di ogni codice e tocca «Conferma». Il Confronto con il tuo foglio usa subito la risposta.$d$
where not exists (select 1 from public.promemoria_titolare where argomento like 'Codici delle stampe di presenza dello studio paghe%');
