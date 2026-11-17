-- 0291: LETTORE dei documenti della categoria «Da verificare» (lotto 1 dei «tipo da riconoscere» rimasti). 17/11/2026.
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Una riga per documento in «letture_varie».
-- Qui la categoria e un contenitore misto (fogli Excel, e-mail stampate, atti legali, schede prodotto, privacy, sicurezza...):
-- la funzione sottotipo_da_verificare(testo) riconosce il tipo dal contenuto; quello che non riconosce resta «tipo da riconoscere».
-- Per ogni documento riconosciuto chiama public.imposta_sottotipo (motivo -> «tipo riconosciuto dal contenuto: ...»).
-- Tipo e categoria non cambiano. Nessun dato inventato: se il testo non dice nulla il documento non viene toccato. Rieseguibile.

create or replace function public.sottotipo_da_verificare(p_testo text)
returns text language plpgsql immutable set search_path = '' as $$
declare
  t text := coalesce(p_testo, '');
  s text := lower(regexp_replace(left(t, 1500), '\s+', ' ', 'g'));
  s3 text := left(s, 300);
  nome text;
  lettere int;
begin
  if t = '' then return null; end if;
  if t like '[testo rimosso%' then return 'file con credenziali (testo rimosso)'; end if;

  -- fogli di calcolo: il nome del foglio e scritto nella prima riga
  if t like '## FOGLIO %' then
    nome := lower(coalesce(substring(t from '^## FOGLIO «([^»]*)»'), ''));
    if nome ~ '^dettagli carta' then return 'foglio: dettaglio carte di pagamento'; end if;
    if nome ~ '^fatture ?(ricevute|cassa)' then return 'foglio: elenco fatture'; end if;
    if nome ~ '^corrispettivi' then return 'foglio: corrispettivi'; end if;
    if nome ~ '^(budget|riepilogo costi|prima nota|assegni|fin vincenzo|finanziamento|pos$|2018|2021)' then return 'foglio: conti, budget e movimenti'; end if;
    if nome ~ '^(ordin|carrello|confronto prezzi|listino|fornitori|dettaglio ordine|buongiorno)' then return 'foglio: ordini, listini e prezzi'; end if;
    if nome ~ '^(matricolario|luigi_|vincenzo_)' then return 'foglio: personale'; end if;
    if nome ~ '^(mittenti attendibili|guida alla compilazione)' then return 'foglio: guida o elenco di servizio'; end if;
    if s ~ 'stipendio netto|matricola,nome,cognome|circuito,matricola' then return 'foglio: personale'; end if;
    if s ~ 'fornitore,data fattura|qta ord|descrizione articolo' then return 'foglio: ordini, listini e prezzi'; end if;
    if s ~ 'pos rt|corrisp' then return 'foglio: corrispettivi'; end if;
    if s ~ 'attivit. contabile|ires|rateazione|importo|causale|imp,' then return 'foglio: conti, budget e movimenti'; end if;
    return 'foglio di calcolo (altro)';
  end if;

  -- elenchi csv
  if s ~ '^id invio;matricola dispositivo' then return 'elenco corrispettivi telematici (csv)'; end if;
  if s ~ '^"?id_gestionale|^id;nome;categoria;descrizione;codice;grammi' then return 'esportazione ricette dal vecchio gestionale'; end if;
  if s ~ '^cessionarionome' then return 'elenco fatture (esportazione)'; end if;
  if s ~ '^data;descrizione;importo' then return 'elenco movimenti (csv)'; end if;

  -- documenti con contenuto chiaro (regole su parole del testo)
  if s ~ 'esito della spedizione|^posteitaliane|express domestic|packlink' then return 'spedizione e consegna'; end if;
  if s ~ 'programmazione tastiera|annullo scontrino epson' then return 'istruzioni registratore di cassa'; end if;
  if s ~ 'regolamento interno aziendale' then return 'regolamento interno'; end if;
  if s ~ 'data protection impact|^informativa sul|informativa sul il d\.lgs' then return 'privacy (valutazione d''impatto, informativa)'; end if;
  if s ~ 'documento di valutazione' then return 'sicurezza sul lavoro (valutazione dei rischi)'; end if;
  if s ~ 'dpr n\. bis' then return 'normativa, articoli e circolari'; end if;
  if s3 ~ 'webmail -|^serial id:' or s ~ 'inviato: .{0,60} a: ' then return 'e-mail stampata'; end if;
  if s ~ 'relata di notifica' then return 'notifica via PEC (relata)'; end if;
  if s ~ 'nomino e costituisco' then return 'procura alle liti'; end if;
  if s ~ 'in nome del popolo italiano' then return 'sentenza'; end if;
  if s ~ 'atto di transazione' then return 'atto di transazione'; end if;
  if s ~ 'pqm|ist\. n\. 1 dep|in accoglimento del ricorso' then return 'atto di causa (ricorso, istanza, memoria)'; end if;
  if s ~ 'diffida|studio legale|s t u d i o|a v v \. r a f f|^avv\.' then return 'lettera di studio legale o diffida'; end if;
  if s3 ~ 'dichiarazione sostitutiva|dichiarazione testimoniale|^il/la sottoscritto|^il sottoscritto' then return 'dichiarazione del sottoscritto'; end if;
  if s ~ 'repertorio n\. .{0,40}compravendita|compravendita repubblica' then return 'atto notarile di compravendita'; end if;
  if s ~ 'ispezione ipotecaria' then return 'visura ipotecaria'; end if;
  if s ~ '^mod\. 69' then return 'registrazione contratto (modello 69)'; end if;
  if s ~ 'euipo|marchio dell.unione' then return 'marchio (EUIPO)'; end if;
  if s ~ 'fidejussione' then return 'fideiussione'; end if;
  if s ~ 'previdenza complementare' then return 'previdenza complementare'; end if;
  if s ~ 'colesterolo' then return 'documento sanitario (personale)'; end if;
  if s ~ 'prenotazione appuntamento' then return 'prenotazione appuntamento'; end if;
  if s ~ 'certificato di assicurazione|attestazione dello stato del rischio' then return 'assicurazione'; end if;
  if s3 ~ 'enel energia' then return 'utenza (energia)'; end if;
  if s3 ~ 'comunicazione di avvenuto ricevimento' then return 'ricevuta di dichiarazione (Agenzia delle Entrate)'; end if;
  if s3 ~ 'servizi telematici|dichiarazione precompilata|fatture elettroniche e altri dati iva|agenzia delle entrate|^genzia|comunicazione non visualizzabile|delega non visualizzabile|dati relativi all.anno' then
    return 'stampa dal sito dell''Agenzia delle Entrate';
  end if;
  if s3 ~ 'webmail -|^serial id:' or s ~ 'inviato: .{0,60} a: ' then return 'e-mail stampata'; end if;
  if s ~ 'carrello consegna pagamento|eco savvy|pro series \||cremomatic|performance core|benvenuto nel gelato|uc unica e versatile|robotcameriere|raccordi rapidi|98 porte' then
    return 'scheda prodotto o catalogo attrezzature';
  end if;
  if s ~ 'ecobonus|bonus gelaterie|^edizione di |lupini|decreto legislativo|il commissario straordinario|domanda di prisco|dpr n\. bis|legge 16 gennaio|tabella 1 tassazione' then
    return 'normativa, articoli e circolari';
  end if;
  if s ~ 'caffetteria latte bianco|bollini misti|sorrento tartaruga|artigiani per passione|bont. per passione|cercasi personale|logo design|bar d.italia|cocktails, birre|sostienici devolvi' then
    return 'menu e materiale promozionale';
  end if;
  if s ~ 'ordine di acquisto n' then return 'ordine di acquisto'; end if;
  if s ~ 'fattura accompagnatoria|^fattura numero|^data pagina n\. fattura|^data pagina fattura|^nr\. fpr' then return 'fattura (copia stampata)'; end if;
  if s ~ 'ricevuta di versamento' then return 'ricevuta di pagamento'; end if;
  if s ~ 'tipo documento numero del .{0,40}nota di debito' then return 'estratto conto fornitore'; end if;
  if s ~ 'fornitore data fattura numero fattura prodotto' then return 'elenco fatture fornitore'; end if;
  if s ~ 'dipendente mese anno stipendio netto' then return 'elenco stipendi'; end if;
  if s ~ '^bonifici di:' then return 'elenco bonifici'; end if;
  if s ~ 'bilancio di esercizio al' then return 'bilancio'; end if;
  if s ~ 'contratto di abbinamento|contratto per il servizio' then return 'contratto'; end if;
  if s ~ 'conferma di attivazione e fruizione firma digitale|emissione di certificati' then return 'firma digitale'; end if;
  if s ~ 'oggetto di conservazione' then return 'conservazione digitale'; end if;
  if s ~ 'istruzioni per accesso alla nuova applicazione' then return 'istruzioni operative'; end if;
  if s ~ 'schema di dichiarazione liberatoria|modello sa-19|^timbro aziendale' then return 'modulo'; end if;
  if s ~ '^voucher ref file' then return 'prenotazione viaggio'; end if;
  if s ~ 'attesa taxi' then return 'ricevute taxi'; end if;
  if s ~ 'pull latest changes|verifica oauth google drive|^: leggo ogni pagina jsx' then return 'appunti tecnici (non contabili)'; end if;
  if length(t) < 160 and s ~ 'pdf compressor pro|powered by tcpdf|scanned by camscanner' then return 'pagina senza contenuto (solo intestazione)'; end if;

  -- testo non leggibile: tanti caratteri strani e poche lettere
  lettere := length(regexp_replace(left(t, 300), '[^A-Za-zÀ-ÿ ]', '', 'g'));
  if lettere < 0.5 * length(left(t, 300)) and length(t) >= 90 then return 'testo illeggibile (da leggere come immagine)'; end if;
  if length(t) < 160 then return 'testo troppo breve'; end if;
  return null;
end $$;

create table if not exists public.letture_varie (
  documento_id uuid primary key,
  area text not null,
  sottotipo text,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.letture_varie is 'Tipo riconosciuto dal CONTENUTO per le categorie miste (prima: Da verificare). Una riga per documento. Scritta da leggi_da_verificare(). completo = falso per testo illeggibile, troppo breve o senza contenuto.';
alter table public.letture_varie enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'letture_varie' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.letture_varie for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.leggi_da_verificare()
returns table(letti integer, riconosciuti integer, completi integer, residui integer)
language plpgsql set search_path = '' as $$
declare r record; st text; n_letti int := 0; n_ric int := 0; n_comp int := 0; n_res int := 0;
begin
  for r in
    select d.id, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.categoria = 'Da verificare' and (d.sottotipo is null or d.motivo ilike '%tipo da riconoscere%')
  loop
    n_letti := n_letti + 1;
    st := public.sottotipo_da_verificare(r.testo);
    if st is null then n_res := n_res + 1; continue; end if;
    n_ric := n_ric + 1;
    insert into public.letture_varie (documento_id, area, sottotipo, completo)
    values (r.id, 'Da verificare', st, st !~ '^(testo illeggibile|testo troppo breve|pagina senza contenuto)')
    on conflict (documento_id) do update set sottotipo = excluded.sottotipo, completo = excluded.completo, letto_il = now();
    if st !~ '^(testo illeggibile|testo troppo breve|pagina senza contenuto)' then n_comp := n_comp + 1; end if;
    perform public.imposta_sottotipo(r.id, st);
  end loop;
  return query select n_letti, n_ric, n_comp, n_res;
end $$;
