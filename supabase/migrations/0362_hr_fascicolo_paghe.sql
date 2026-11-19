-- 0362: HR, «Fascicolo paghe» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione.
-- Un solo calcolo: la pagina legge queste due viste e ricava da lì tutte e sei le schede (saldi, partitario, cedolini, pagamenti, da cercare, da chiarire).
--  - dovuto del mese = netto del cedolino + acconto trattenuto in busta (voce «Recupero acconto», regola del titolare); netto negativo con importo firmato;
--  - pagato = bonifici non esclusi (tipo «acconto»); gli esclusi (prestiti, utili, conciliazioni) si vedono a parte;
--  - si parte dal 2023 (più dicembre 2022 per Vincenzo e Valerio): le righe «storico» restano fuori.

create or replace view public.paghe_cedolini with (security_invoker = true) as
select p.id as partitario_id, p.dipendente, c.id as cedolino_id, c.anno, c.mese, c.tipo as tipo_cedolino, p.data,
       coalesce(p.importo_firmato, p.importo) as netto,
       coalesce(r.importo, 0) as recupero_acconto,
       coalesce(p.importo_firmato, p.importo) + coalesce(r.importo, 0) as dovuto,
       c.documento_id,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1) as drive_id,
       p.nota
  from public.partitario_stipendi p
  join public.cedolini c on c.id = p.cedolino_id
  left join public.recuperi_acconto_cedolino r on r.dipendente = p.dipendente and r.anno = c.anno and r.mese = c.mese and c.tipo = 'mensile'
 where p.tipo = 'cedolino' and not p.escluso and not p.storico;

create or replace view public.paghe_pagamenti with (security_invoker = true) as
select p.id as partitario_id, p.dipendente, p.data, p.importo, p.escluso, p.motivo_esclusione, p.nota, p.movimento_id,
       coalesce(r.riferimento, p.riferimento) as riferimento, r.causale, r.certezza, r.fonti,
       m.descrizione as mov_descrizione, m.data_contabile as mov_data,
       coalesce(
         (select x.drive_id from public.documenti_posizioni x where x.documento_id = r.documento_id order by x.id limit 1),
         (select x.drive_id from public.estratti e join public.documenti_posizioni x on x.documento_id = e.documento_id where e.id = m.estratto_id order by x.id limit 1)
       ) as prova_drive_id,
       case when r.documento_id is not null then 'ricevuta del bonifico' when m.id is not null then 'estratto conto' end as prova_tipo
  from public.partitario_stipendi p
  left join public.pagamenti_riferimenti r on r.partitario_id = p.id
  left join public.movimenti_banca m on m.id = p.movimento_id
 where p.tipo = 'acconto' and not p.storico;

-- Escludere un pagamento dagli stipendi (prestito, utili, altro) o rimetterlo tra gli stipendi. Ogni scelta resta nel registro delle riassegnazioni.
create or replace function public.pagamento_stipendio_stato(p_id bigint, p_escluso boolean, p_motivo text default null)
returns void language plpgsql security definer set search_path to '' as $f$
declare v_dip text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select dipendente into v_dip from public.partitario_stipendi where id = p_id and tipo = 'acconto';
  if v_dip is null then raise exception 'pagamento % non trovato', p_id; end if;
  update public.partitario_stipendi set
    escluso = p_escluso,
    motivo_esclusione = case when p_escluso then coalesce(nullif(btrim(p_motivo), ''), 'non è stipendio (scelta del titolare)') else null end,
    nota = concat_ws(' | ', nullif(nota, ''), '[0362] ' || case when p_escluso then 'escluso dagli stipendi' else 'rimesso tra gli stipendi' end || ' dal titolare il ' || to_char(current_date, 'DD/MM/YYYY'))
  where id = p_id;
  insert into public.riassegnazioni_pagamenti (partitario_id, da_dipendente, a_dipendente, azione, nota)
  values (p_id, v_dip, case when p_escluso then null else v_dip end, case when p_escluso then 'non stipendio' else 'riassegnato' end, nullif(btrim(p_motivo), ''));
end $f$;

-- Il titolare conferma che un bonifico «da confermare» è proprio lo stipendio di quella persona.
create or replace function public.pagamento_stipendio_conferma(p_id bigint)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if not exists (select 1 from public.pagamenti_riferimenti where partitario_id = p_id) then raise exception 'pagamento % senza riferimento', p_id; end if;
  update public.pagamenti_riferimenti set certezza = 'certo',
    nota = concat_ws(' | ', nullif(nota, ''), '[0362] confermato dal titolare il ' || to_char(current_date, 'DD/MM/YYYY'))
  where partitario_id = p_id;
end $f$;
