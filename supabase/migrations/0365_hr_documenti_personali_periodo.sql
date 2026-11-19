-- 0365: «Documenti personali»: periodo e ordine di ogni documento, letti dentro i documenti stessi (19/11/2026).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire.
-- Nessuna parola di cancellazione. Colonne nuove in fondo alla vista documenti_personali:
--   periodo = mese del cedolino (letto dal cedolino), anno della CU (letto dalla CU), data e importo del bonifico (letti dalla ricevuta/estratto),
--             oppure l'anno di riferimento del documento; vuoto se non c'è;
--   ordine  = testo per ordinare dal più recente (non è mai ricavato dal titolo del file).
create or replace view public.documenti_personali as
select dp.documento_id, dp.dipendente_id, p.nominativo, dp.fonte, dp.multipla,
       case when dp.fonte = 'cedolino letto' then 'Cedolini'
            when dp.fonte = 'ricevuta del bonifico di stipendio' then 'Bonifici'
            when dp.fonte = 'certificazione unica letta' or d.categoria = 'Personale - certificazioni uniche' then 'CU'
            when d.categoria = 'Personale - prospetti paghe' then 'Prospetti paghe e Libro unico'
            when d.categoria = 'Personale - comunicazioni obbligatorie' then 'Comunicazioni obbligatorie (Unilav)'
            when d.categoria = 'Personale - contratti' then 'Contratti'
            when d.categoria = 'Personale - dichiarazioni dei dipendenti' then 'Dimissioni e dichiarazioni'
            when d.categoria in ('Personale - formazione', 'Formazione 4.0', 'Fondo nuove competenze', 'Tirocini') then 'Formazione e attestati'
            when d.categoria = 'Personale - presenze' then 'Fogli presenze'
            when d.categoria = 'INPS - comunicazioni' then 'Comunicazioni INPS'
            when d.categoria = 'Personale - TFR' then 'TFR'
            when d.categoria = 'Personale - curriculum' then 'Curriculum'
            else 'Altri documenti' end as gruppo,
       d.categoria, d.anno_riferimento, d.nome_file, d.creato_il,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = d.id order by x.id limit 1) as drive_id,
       case when dp.fonte = 'cedolino letto' then (select to_char(make_date(c.anno, c.mese, 1), 'MM/YYYY') || case when c.tipo <> 'mensile' then ' (' || c.tipo || ')' else '' end
                                                     from public.cedolini c where c.documento_id = dp.documento_id and c.codice_fiscale = p.codice_fiscale limit 1)
            when dp.fonte = 'certificazione unica letta' then (select 'anno ' || u.anno_cu from public.cu_percipienti u where u.documento_id = dp.documento_id and u.cf_percipiente = p.codice_fiscale limit 1)
            when dp.fonte = 'ricevuta del bonifico di stipendio' then (select to_char(r.data, 'DD/MM/YYYY') || ' · ' || r.importo || ' €' from public.pagamenti_riferimenti r where r.documento_id = dp.documento_id and upper(r.dipendente) = upper(p.nominativo) order by r.data desc limit 1)
            else d.anno_riferimento::text end as periodo,
       case when dp.fonte = 'cedolino letto' then (select to_char(make_date(c.anno, c.mese, 1), 'YYYY-MM') from public.cedolini c where c.documento_id = dp.documento_id and c.codice_fiscale = p.codice_fiscale limit 1)
            when dp.fonte = 'certificazione unica letta' then (select u.anno_cu || '-13' from public.cu_percipienti u where u.documento_id = dp.documento_id and u.cf_percipiente = p.codice_fiscale limit 1)
            when dp.fonte = 'ricevuta del bonifico di stipendio' then (select to_char(r.data, 'YYYY-MM-DD') from public.pagamenti_riferimenti r where r.documento_id = dp.documento_id and upper(r.dipendente) = upper(p.nominativo) order by r.data desc limit 1)
            else coalesce(d.anno_riferimento::text || '-00', to_char(d.creato_il, 'YYYY-MM')) end as ordine
  from public.documenti_persone dp
  join public.documenti d on d.id = dp.documento_id
  join public.dipendenti p on p.id = dp.dipendente_id
 where public.ammesso();
