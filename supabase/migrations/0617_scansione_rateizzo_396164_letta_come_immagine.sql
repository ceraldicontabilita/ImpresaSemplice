-- 0617: «rateizzo cartella  VERBALE.pdf» era segnato «Da eliminare - Scansioni senza testo» solo perché il PDF non ha testo.
-- Letto come immagine il 22/11/2026: è la prima pagina della lettera di accoglimento dell'istanza di rateizzazione
-- protocollo 396164 del 15/12/2016 (Equitalia, CERALDI GROUP SRL, 72 rate): la stessa lettera dei due file già letti.
-- Il tipo si decide dal contenuto (regola del titolare 19/11/2026). Il file non si sposta e non si cancella: lo decide il titolare.
update public.documenti
   set sottotipo = 'rateizzazione_accoglimento', categoria = 'Riscossione e cartelle'
 where id = '46db3019-c440-4773-8701-e1e2cc34fffe' and categoria = 'Da eliminare - Scansioni senza testo';

update public.censimento_contenuto c
   set tipo_contenuto = 'rateizzazione_accoglimento',
       cartella = '04 Tributi e contributi/Riscossione e cartelle/2016',
       categoria_vista = 'Riscossione e cartelle',
       data_documento = date '2016-12-15',
       nome_nuovo = 'Riscossione e cartelle - rateizzazione_accoglimento - Agenzia delle entrate-Riscossione del 2016-12-15 - pagina 1 scansione [' || left((select d.sha256 from public.documenti d where d.id = c.documento_id), 6) || '].pdf',
       nota = 'Letto come immagine il 22/11/2026: prima pagina (scansione) della lettera di accoglimento, protocollo 396164 del 15/12/2016, Equitalia, 72 rate. Stessa lettera dei due file già letti col testo.'
 where c.documento_id = '46db3019-c440-4773-8701-e1e2cc34fffe' and c.tipo_contenuto = 'Da eliminare - Scansioni senza testo' and c.approvato_il is null;
