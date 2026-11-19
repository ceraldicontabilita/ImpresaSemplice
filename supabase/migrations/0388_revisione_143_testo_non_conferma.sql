-- Revisione dei 143 documenti con stato «il testo non conferma la categoria» (19/11/2026).
-- Dati già applicati sul database il 19/11/2026: rieseguire non cambia niente (lo stato non esiste più per questi documenti).
-- Letti uno a uno: 8 categorie cambiate, 135 confermate. Tutto registrato in categorie_correzioni con il motivo.
with base as (
  select d.id, d.categoria, d.sottotipo, t.testo
  from censimento_confronto v join documenti d on d.id = v.documento_id join documenti_testo t on t.documento_id = d.id
  where v.stato = 'il testo non conferma la categoria'
), giudizio as (
  select id, categoria da,
    case when sottotipo = 'tirocinio: progetto formativo individuale' and testo ~ 'PROGETTO FORMATIVO INDIVIDUALE' then 'Tirocini'
         when categoria = 'Camera di Commercio' and testo ~* 'Verbale dell.assemblea dei soci' then 'Atti societari'
         when categoria = 'F24' and sottotipo = 'ticket INPS' and testo ~ 'DETTAGLIO TICKET N' then 'INPS - comunicazioni'
         else categoria end a,
    case when sottotipo = 'tirocinio: progetto formativo individuale' then 'letto il 19/11/2026: progetto formativo individuale di un tirocinio, non un contratto di lavoro'
         when categoria = 'Camera di Commercio' and testo ~* 'Verbale dell.assemblea dei soci' then 'letto il 19/11/2026: verbale dell''assemblea dei soci che approva il bilancio'
         when categoria = 'F24' and sottotipo = 'ticket INPS' then 'letto il 19/11/2026: ticket INPS del Cassetto previdenziale sui pagamenti F24, come gli altri 105 ticket'
         when categoria = 'POS e pagamenti elettronici' and testo ~* 'satispay' then 'confermata leggendo il testo il 19/11/2026: ricevuta della banca per un accredito di Satispay (incassi elettronici)'
         when categoria = 'POS e pagamenti elettronici' then 'confermata leggendo il testo il 19/11/2026: giroconto dalla carta SumUp al conto (incassi elettronici)'
         when categoria = 'PayPal - estratti' then 'confermata leggendo il testo il 19/11/2026: estratto conto mensile PayPal'
         when categoria = 'Fatture estere' then 'confermata leggendo il testo il 19/11/2026: fattura di SumUp (Irlanda o Regno Unito)'
         when categoria = 'INPS - regolarità contributiva' then 'confermata leggendo il testo il 19/11/2026: richiesta sul Durc interno (regolarità contributiva)'
         when categoria = 'Personale - comunicazioni obbligatorie' then 'confermata leggendo il testo il 19/11/2026: UniLav di avvio di un tirocinio, resta tra le comunicazioni obbligatorie'
    end motivo
  from base
), reg as (
  insert into categorie_correzioni (documento_id, da, a, motivo) select id, da, a, motivo from giudizio where motivo is not null returning documento_id, da, a
), upd as (
  update documenti d set categoria = r.a, guardato_il = now() from reg r where r.documento_id = d.id and r.da is distinct from r.a returning d.id
)
update censimento_contenuto c set categoria_vista = '(da ricensire)' from reg r where r.documento_id = c.documento_id;

-- i due verbali di assemblea avevano il tipo «documento del Registro Imprese»: corretto, così il nome non inganna
with u as (
  update documenti d set sottotipo = 'verbale dell''assemblea dei soci (approvazione del bilancio)'
  where d.categoria = 'Atti societari' and d.sottotipo = 'documento del Registro Imprese o della Camera di Commercio'
    and d.id in (select documento_id from categorie_correzioni where motivo like 'letto il 19/11/2026: verbale%') returning d.id
)
update censimento_contenuto c set categoria_vista = '(da ricensire)' from u where u.id = c.documento_id;

select public.censisci_contenuto(500);
select public.censimento_nomi_ricchi();
select public.censimento_approva_sicuri();
select public.censimento_approva_spostamenti();
