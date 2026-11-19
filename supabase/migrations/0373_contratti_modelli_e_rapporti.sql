-- 0373: HR, «Assunzione e contratti» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
-- 1) contratti_modelli: due modelli di contratto ricavati dal testo dei contratti già archiviati dal titolare (non scritti da me):
--      «tempo determinato part-time» dal contratto del 2024 (CCNL del 5/06/2024) e «tempo indeterminato» dal contratto del 2021.
--    Si sono sostituiti solo i dati della persona e le cifre con segnaposto {{…}}; il testo delle clausole è quello dei documenti.
--    Nel modello a tempo indeterminato la tabella retributiva del CCNL del 2018 è fuori data: al suo posto c'è il segnaposto {{RETRIBUZIONE_CCNL}} da completare.
-- 2) rapporti_dettaglio: dati del rapporto letti dal cedolino più recente (livello, mansione, codice CNEL, paga oraria) e dal contratto archiviato
--    (mansione, livello, qualifica, CCNL, ore settimanali, paga oraria, inizio e fine). Dato mancante = vuoto.
create table if not exists public.contratti_modelli (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  tipo text not null check (tipo in ('determinato', 'indeterminato')),
  testo text not null,
  fonte_documento_id uuid references public.documenti(id) unique,
  creato_il timestamptz not null default now()
);
alter table public.contratti_modelli enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.contratti_modelli'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.contratti_modelli for select using ((select public.ammesso()));
  end if;
end $p$;

insert into public.contratti_modelli (nome, tipo, testo, fonte_documento_id)
select 'Tempo determinato, part-time (modello del 2024)', 'determinato',
  regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
    regexp_replace(t.testo, '\s+', ' ', 'g'),
    '^ ?MODELLO DI ', ''),
    '(in persona del legale rappresentante ).*?(, con sede legale)', '\1{{RAPPRESENTANTE}}\2'),
    '(Lavoratore: ).*?( CONVENGONO)', '\1{{LAVORATORE}}\2'),
    '(OGGETTO, MANSIONI, INQUADRAMENTO ).*?( PATTO DI PROVA)', '\1{{OGGETTO}}\2'),
    '(L.orario di lavoro è di )[0-9]+( ore settimanali)', '\1{{ORE_ORARIO}}\2'),
    '(pari ad euro )[0-9]+,[0-9]{2}( ora)', '\1{{PAGA}}\2'),
    '(Napoli )[0-9]{2}/[0-9]{2}/[0-9]{4}( Datore di lavoro Lavoratore ALLEGATI)', '\1{{DATA_FIRMA}}\2'),
  d.id
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
 where d.id = 'ae656cc0-e64b-42b9-b9a6-164f46181bf5'
on conflict (fonte_documento_id) do nothing;

insert into public.contratti_modelli (nome, tipo, testo, fonte_documento_id)
select 'Tempo indeterminato (modello del 2021)', 'indeterminato',
  regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
    regexp_replace(t.testo, '\s+', ' ', 'g'),
    '^ ?MODELLO DI ', ''),
    '(in persona del legale rappresentante ).*?(, con sede legale)', '\1{{RAPPRESENTANTE}}\2'),
    '(Lavoratore: ).*?( CONVENGONO)', '\1{{LAVORATORE}}\2'),
    '(OGGETTO, MANSIONI, INQUADRAMENTO ).*?( PATTO DI PROVA)', '\1{{OGGETTO}}\2'),
    '(L.orario di lavoro è di )[0-9]+( ore settimanali)', '\1{{ORE_ORARIO}}\2'),
    '(pari ad euro )[0-9]+,[0-9]{2}( ora)', '\1{{PAGA}}\2'),
    '(11\. RETRIBUZIONE ).*?( 12\. Previdenza)', '\1{{RETRIBUZIONE_CCNL}}\2'),
    '(Napoli )[0-9]{2}/[0-9]{2}/[0-9]{4}( Datore di lavoro Lavoratore ALLEGATI)', '\1{{DATA_FIRMA}}\2'),
  d.id
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
 where d.id = 'f500ccac-50a2-4721-bd62-69f9c6bb40a6'
on conflict (fonte_documento_id) do nothing;

-- Dati del rapporto di ogni persona: cedolino più recente (formato Zucchetti 2023) e contratto archiviato più recente. La tabella dipendenti è chiusa: vista con controllo ammesso().
create or replace view public.rapporti_dettaglio as
with ult as (
  select distinct on (upper(c.nominativo)) upper(c.nominativo) as nom, c.anno, c.mese, regexp_replace(t.testo, '\s+', ' ', 'g') as tt,
         (select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1) as drive_cedolino
    from public.cedolini c join public.documenti_testo t on t.documento_id = c.documento_id
   where c.formato = 'Zucchetti 2023' and c.tipo = 'mensile'
   order by upper(c.nominativo), c.anno desc, c.mese desc
), contr as (
  select distinct on (dp.dipendente_id) dp.dipendente_id, d.id as documento_id, regexp_replace(t.testo, '\s+', ' ', 'g') as tt,
         (select x.drive_id from public.documenti_posizioni x where x.documento_id = d.id order by x.id limit 1) as drive_contratto
    from public.documenti_persone dp
    join public.documenti d on d.id = dp.documento_id
    join public.documenti_testo t on t.documento_id = d.id
   where d.categoria = 'Personale - contratti' and not dp.multipla
     and regexp_replace(t.testo, '\s+', ' ', 'g') ~* 'CONTRATTO (INDIVIDUALE )?DI LAVORO'
   order by dp.dipendente_id, to_date((regexp_match(regexp_replace(t.testo, '\s+', ' ', 'g'), 'decorre dal ([0-9]{2}/[0-9]{2}/[0-9]{4})'))[1], 'DD/MM/YYYY') desc nulls last, d.creato_il desc
)
select p.id as dipendente_id, p.nominativo,
       trim((regexp_match(u.tt, '([A-Z]{2,4} ?[0-9]+''?) Livello'))[1]) as livello_cedolino,
       (regexp_match(u.tt, '[0-9]{2}-[0-9]{2}-[0-9]{4} [0-9]{2}-[0-9]{2}-[0-9]{4} (?:[0-9]{2}-[0-9]{2}-[0-9]{4} )?([A-Z][A-Z'' \.]+?) INPS'))[1] as mansione_cedolino,
       (regexp_match(u.tt, 'CNEL ([A-Z0-9]{4})'))[1] as cnel,
       public.it_numero((regexp_match(u.tt, 'PROSSIMO SCATTO (?:[0-9]{2}-[0-9]{4} )?([0-9]+,[0-9]{5})'))[1]) as paga_oraria_cedolino,
       u.anno as cedolino_anno, u.mese as cedolino_mese, u.drive_cedolino,
       case when c.tt ~* 'A TEMPO INDETERMINATO' then 'tempo indeterminato' when c.tt ~* 'A TEMPO DETERMINATO' then 'tempo determinato' end as contratto_tipo,
       (regexp_match(c.tt, 'seguenti mansion[ei]:? (?:di )?(.+?) inquadrat'))[1] as contratto_mansione,
       (regexp_match(c.tt, 'nel livello (\S+) e con qualifica'))[1] as contratto_livello,
       (regexp_match(c.tt, 'con qualifica (\S+) del Ccnl'))[1] as contratto_qualifica,
       (regexp_match(c.tt, 'del Ccnl (.+?) L.assunzione'))[1] as contratto_ccnl,
       to_date((regexp_match(c.tt, 'decorre dal ([0-9]{2}/[0-9]{2}/[0-9]{4})'))[1], 'DD/MM/YYYY') as contratto_dal,
       to_date((regexp_match(c.tt, 'decorre dal [0-9]{2}/[0-9]{2}/[0-9]{4} al ([0-9]{2}/[0-9]{2}/[0-9]{4})'))[1], 'DD/MM/YYYY') as contratto_al,
       (regexp_match(c.tt, 'di ([0-9]+) ore settimanali PATTO'))[1] as contratto_ore,
       public.it_numero((regexp_match(c.tt, 'pari ad euro ([0-9]+,[0-9]{2}) ora'))[1]) as contratto_paga_ora,
       c.drive_contratto
  from public.dipendenti p
  left join ult u on u.nom = upper(p.nominativo)
  left join contr c on c.dipendente_id = p.id
 where public.ammesso();
