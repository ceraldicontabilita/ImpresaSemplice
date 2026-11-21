-- 0568: prima lista dei mittenti da scartare (titolare, 21/11/2026), ricavata dalla statistica dei 7.503 messaggi che scattano (463 mittenti diversi).
-- Colonna criterio: se c'è, è un pezzo della ricerca Gmail (es. «from:x subject:y») e la ricerca lo esclude intero; se manca si esclude -from:<mittente>.
-- Tutto riattivabile dalla pagina «Posta da leggere» (attivo = false), niente si cancella.
alter table public.posta_mittenti_scartati add column if not exists criterio text;
insert into public.posta_mittenti_scartati (mittente, motivo, criterio) values
 ('no.reply.info.bonifico@tecmarketservizi.it', 'Avvisi «Info Bonifico YouBusiness Web» della banca (circa 1.455 messaggi). Regola del titolare 20/11/2026: i nomi e le causali di queste email non sono una fonte; le ricevute vere sono i PDF della banca.', null),
 ('noreply@fatturazioneelettronica.aruba.it', 'Notifiche e copie PDF delle fatture elettroniche di Aruba (circa 1.204 messaggi): le fatture arrivano da SdI e da Drive.', null),
 ('PEC: ricevute di accettazione', 'Ricevute automatiche «ACCETTAZIONE:» della PEC (circa 400 messaggi): non sono messaggi da leggere. Si riattiva se servono come prova di invio.', 'from:posta-certificata subject:accettazione'),
 ('PEC: ricevute di consegna', 'Ricevute automatiche «CONSEGNA:» della PEC (circa 450 messaggi): non sono messaggi da leggere. Si riattiva se servono come prova di consegna.', 'from:posta-certificata subject:consegna')
on conflict (mittente) do nothing;
