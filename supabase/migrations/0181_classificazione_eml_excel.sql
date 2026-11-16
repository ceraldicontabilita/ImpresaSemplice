-- Classificazione dei documenti letti da e-mail (.eml) e fogli di calcolo (.xlsx, .xls, .xlsm, .csv) del vecchio gestionale (16/11/2026).
-- E-mail: ricevute PEC di invio all'INPS (accettazione/consegna) → «PEC e comunicazioni»; comunicazione INPS → «INPS - comunicazioni».
with u as (update public.documenti d set categoria = case when t.testo ~* 'SUBJECT: (ACCETTAZIONE|CONSEGNA): ' then 'PEC e comunicazioni' else 'INPS - comunicazioni' end
  from public.documenti_testo t where t.documento_id = d.id and d.mime = 'message/rfc822' and d.categoria is null returning d.id, d.categoria)
insert into public.categorie_correzioni (documento_id, da, a, motivo)
select id, null, categoria, 'e-mail dal vecchio gestionale: ricevuta PEC di invio all''INPS (accettazione/consegna) o comunicazione INPS (16/11/2026)' from u;
-- Fogli di calcolo e csv: dal contenuto; quello che non si riconosce resta «Da verificare».
with c as (select d.id, case
  when t.testo ~* 'Foglio presenze|Monitoraggio Delle Ferie|gestione ferie' then 'Personale - presenze'
  when t.testo ~* 'Lista buste paga|Totale Retribuzione|PAGAMENTO BUSTE PAGA|Indice foglio:,Paghe|Prima Nota Salari|salari|calcolo ferie|Lista dipendenti|Lista documenti|^## FOGLIO «Worksheet» \(A1:N\d+\) Cognome|Dati_Dipendenti|Bilancio per l.anno|Allegato [45]' or d.nome_file ~* 'salari|acconti|dipendenti|buste paga|ferie|tfr' then 'Personale - prospetti paghe'
  when t.testo ~* '^Esecuzione;Ordinante|Ragione Sociale.{0,6}Data contabile|Data contabile,Importo|Bonifici Dipendenti|Elenco bonifici' or d.nome_file ~* 'bonifici|ElencoEntrateUscite|estratto conto' then 'Banca - liste movimenti'
  when t.testo ~* 'payment_uid,payment_date' then 'POS e pagamenti elettronici'
  when t.testo ~* 'Registro assegni' then 'Banca - liste movimenti'
  else 'Da verificare' end cat
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.mime in ('application/vnd.ms-excel', 'text/csv') and d.categoria is null),
u as (update public.documenti d set categoria = c.cat from c where c.id = d.id returning d.id, c.cat)
insert into public.categorie_correzioni (documento_id, da, a, motivo)
select id, null, cat, 'foglio di calcolo/csv dal vecchio gestionale, classificato dal contenuto (16/11/2026)' from u;
