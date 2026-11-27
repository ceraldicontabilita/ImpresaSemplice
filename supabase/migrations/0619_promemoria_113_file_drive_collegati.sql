-- 0619: risposta al promemoria 113 (titolare, 22/11/2026: «non so a cosa sono collegati altri file»).
-- Controllo nel database dei 31 link Drive del rateizzo 396164: solo 3 file sono collegati al gestionale
-- (documenti_posizioni): «rateizzo cartella VERBALE.pdf» (scansione) e le due lettere «Riscossione e cartelle - rateizzazione_accoglimento» [742b03] e [6087ab].
-- Gli altri 27 file (copie della lettera, fogli Excel, script di prova) non sono letti da nessuna tabella: toglierli non rompe il gestionale.
update public.promemoria_titolare
   set dettaglio = dettaglio || ' | 22/11/2026, punto 3: controllato nel database. Dei 31 link che hai incollato solo 3 file sono collegati al gestionale e vanno tenuti: la scansione «rateizzo cartella VERBALE.pdf» e le due lettere «Riscossione e cartelle - rateizzazione_accoglimento ... [742b03]» e «[6087ab]». Gli altri file (copie della lettera, fogli Excel, script di prova) e la cartella «RATEIZZO 396164» non sono letti da nessuna tabella: toglierli non rompe il gestionale. Non cestino niente finché non lo dici tu (sono file tuoi).'
 where id = 113 and dettaglio not like '%punto 3: controllato nel database%';
