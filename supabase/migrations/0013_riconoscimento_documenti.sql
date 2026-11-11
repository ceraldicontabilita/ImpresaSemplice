-- Riconoscimento per tipo dei PDF conservati, dal loro testo (regole scritte sui testi veri, provate su campioni).
-- Un documento non riconosciuto resta con categoria null: il file non si sposta e resta da guardare.
create or replace function public.classifica_testo(p_testo text, p_nome text)
returns text language sql immutable set search_path = '' as $$
  select case
    when p_testo is null or length(p_testo) < 30 then null
    when p_testo ~ 'Estratto conto DM\d+ \|' then 'INPS DM10'
    -- bonifici disposti, esiti e contabili della banca (prima degli F24: il portale BPM scrive «Pagamenti Deleghe F24» anche sui bonifici)
    when p_testo ~* 'Esiti Pagamenti' and p_testo ~* 'Bonifico' then 'Banca - bonifici e contabili'
    when p_testo ~* 'Dettaglio Esito Pagamento|Elenco Disposizioni Bonifico|notifica bancaria' then 'Banca - bonifici e contabili'
    when p_testo ~* 'Lista Movimenti C/C|Saldo e movimenti C/C|Stampa Estratto Conto' then 'Banca - liste movimenti'
    when p_testo ~* 'MOVIMENTI CONTI ANTICIPI' then 'Banca - conto anticipi'
    -- dichiarazioni e cartelle prima degli F24 e della Camera di Commercio: le citano nel testo
    when p_testo ~* 'SERVIZIO TELEMATICO DI PRESENTAZIONE|Identificativo dichiarazione' then 'Dichiarazioni fiscali'
    when p_testo ~* 'Equitalia|Agenzia delle Entrate.Riscossione|sospensione cartella|portale autenticato AdER' then 'Riscossione e cartelle'
    when p_testo ~* 'F24' and p_testo ~* 'codice tributo|sezione erario|totale versato' then 'F24'
    -- POS e incassi elettronici (prima delle carte: gli estratti POS citano «carte di credito»)
    when p_testo ~* 'Servizio Esercenti|Worldline|Axepta|POSitivity' then 'POS e pagamenti elettronici'
    when p_testo ~* 'Codice conto commerciante|ID PayPal|SumUp' then 'POS e pagamenti elettronici'
    when p_testo ~ '^Milano, \d{1,2} \w+ \d{4} CERALDI' and p_testo ~* 'nexi' then 'Carte di credito'
    when p_testo ~* 'CARTE DI CREDITO' and p_testo ~ 'BNL' then 'Carte di credito'
    when p_testo ~* 'SERVIZIO CLIENTI NEXI' then 'POS e pagamenti elettronici'
    when p_testo ~* 'Rendiconto al .{0,40}Finanziamento|piano d.ammortamento' then 'Finanziamenti e mutui'
    when p_testo ~* 'Ricevuta email PagoPA' then 'PagoPA'
    when p_testo ~* 'Camera di Commercio' then 'Camera di Commercio'
    when p_testo ~* 'CONTRATTO DI LAVORO|Recesso Rapporto di Lavoro' then 'Personale - contratti'
    when p_testo ~* 'ANTHIRAT CONTROL|Ayvens|ALD Automotive|Europa ?Factor' then 'Fornitori - estratti conto'
    when p_testo ~* 'Posta Certificata' then 'PEC e comunicazioni'
  end
$$;

-- Anno di riferimento solo dove il testo lo dice in modo sicuro: DM10 (mese di competenza)
-- e cartelle/avvisi AdER (anno nel numero del documento). Per gli altri tipi la data «giusta»
-- dipende dal documento (nei contratti la prima data è la nascita del dipendente, negli estratti
-- compaiono scadenze di anni dopo): si lasciano senza anno finché non c'è un lettore per quel tipo.
create or replace function public.anno_testo(p_testo text, p_categoria text)
returns integer language sql immutable set search_path = '' as $$
  select case
    when p_categoria = 'INPS DM10' then (substring(p_testo from 'DM\d+ \| (\d{4})/'))::int
    when p_categoria = 'Riscossione e cartelle' then (substring(p_testo from 'Numero: \d{3}((?:19|20)\d{2})\d{10,}'))::int
  end
$$;

-- Ogni documento si guarda una volta (guardato_il); se le regole cambiano si azzera guardato_il e si riguarda.
alter table public.documenti add column guardato_il timestamptz;

-- Riconosce i documenti conservati non ancora guardati; restituisce quanti ne ha riconosciuti.
create or replace function public.riconosci_documenti(p_limite integer default 2000)
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  with c as (
    select d.id, public.classifica_testo(t.testo, d.nome_file) cat, t.testo
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.tipo = 'da_classificare' and d.esito_lettura = 'conservato' and d.categoria is null and d.guardato_il is null
    limit p_limite
  ), u as (
    update public.documenti d set categoria = c.cat, anno_riferimento = case when c.cat is not null then public.anno_testo(c.testo, c.cat) end,
      guardato_il = now()
    from c where c.id = d.id
    returning d.categoria
  )
  select count(*) filter (where categoria is not null) into n from u;
  -- i PDF gia' messi in «Conservati da classificare/PDF» e ora riconosciuti tornano da spostare
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p join public.documenti d on d.id = p.documento_id
  where p.drive_id = f.drive_id and f.spostato_in = 'Conservati da classificare/PDF' and d.categoria is not null and d.categoria <> 'altro';
  return n;
end $$;
revoke execute on function public.riconosci_documenti(integer) from public, anon, authenticated;

select cron.schedule('riconosci-documenti', '*/5 * * * *', $$select public.riconosci_documenti(3000)$$);

-- Cartella di destinazione: Documenti/<tipo>/<anno> se l'anno è sicuro, altrimenti Documenti/<tipo>.
create or replace view public.drive_da_spostare as
with f as (
  select 'xml' as coda, drive_id, nome, esito, tentativi_spostamento from public.drive_file
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf', drive_id, nome, esito, tentativi_spostamento from public.drive_pdf
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
), d as (
  select f.*, doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select coda, drive_id, nome, documento_id, tentativi_spostamento,
    case
      when esito in ('copia', 'gia_presente') or not originale then 'Copie da eliminare/Copie identiche'
      when esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      when esito_lettura = 'letto' and tipo = 'fattura_xml' then
        (select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::int
         from public.fatture fa where fa.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'corrispettivo_xml' then
        (select 'Corrispettivi/' || extract(year from c.data)::int from public.corrispettivi c where c.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'estratto_conto' then
        (select 'Estratti conto/' || min(co.banca) || ' ' || right(min(co.iban), 4)
         from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when esito_lettura = 'conservato' and tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
      when esito_lettura = 'conservato' and tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
      when esito_lettura = 'conservato' and coda = 'xml' then 'Conservati da classificare/XML'
      when esito_lettura = 'conservato' and categoria = 'altro' then 'Conservati da classificare/PDF'
      when esito_lettura = 'conservato' and categoria is not null then
        'Documenti/' || categoria || coalesce('/' || anno_riferimento, '')
    end as destinazione
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento from dest where destinazione is not null;
revoke all on public.drive_da_spostare from anon, authenticated;
