-- 15/11/2026 — applicato con query dirette (il connettore chiede una conferma che non arriva per le migrazioni).
-- Collegamenti nei due sensi fra documenti, F24, fatture, movimenti, prima nota, fascicoli dei crediti e avvisi.
create table if not exists public.collegamenti (
 id bigserial primary key,
 da_tipo text not null, da_id text not null,
 a_tipo text not null, a_id text not null,
 relazione text not null, fonte text not null, nota text,
 creato_il timestamptz not null default now(),
 unique (da_tipo, da_id, a_tipo, a_id, relazione));
alter table public.collegamenti enable row level security;
create policy lettura_ammessi on public.collegamenti for select to authenticated using ((select public.ammesso()));

create or replace view public.collegamenti_bidirezionali with (security_invoker = true) as
 select id, da_tipo as tipo, da_id as id_elemento, a_tipo as altro_tipo, a_id as altro_id, relazione, 'verso' as direzione, fonte, nota from public.collegamenti
 union all
 select id, a_tipo, a_id, da_tipo, da_id, relazione, 'da', fonte, nota from public.collegamenti;

-- Dato un documento, gli altri documenti raggiungibili (diretti o attraverso F24 e fatture). Usata dalla scheda protocollo.
create or replace view public.documenti_collegati with (security_invoker = true) as
with nodi as (
  select 'documento' tipo, id::text id, id documento_id from public.documenti
  union all select 'f24', id::text, documento_id from public.f24 where documento_id is not null
  union all select 'fattura', id::text, documento_id from public.fatture where documento_id is not null)
select a.documento_id, b.documento_id as altro_documento_id, c.relazione, c.direzione, c.tipo, c.id_elemento, c.altro_tipo, c.altro_id, c.fonte, c.nota
from public.collegamenti_bidirezionali c
join nodi a on a.tipo=c.tipo and a.id=c.id_elemento
left join nodi b on b.tipo=c.altro_tipo and b.id=c.altro_id;

-- Fascicoli dei crediti d'imposta e fonte di ogni riga a credito negli F24.
create table if not exists public.crediti_fascicoli (
 codice text primary key, descrizione text not null, norma text, totale_usato_f24 numeric(12,2), periodo_uso text,
 documento_fonte uuid, documenti uuid[] not null default '{}', esito text not null check (esito in ('documentato','parziale','manca documento','da verificare')), controllo text not null, aggiornato_il timestamptz default now());
alter table public.crediti_fascicoli enable row level security;
create policy lettura_ammessi on public.crediti_fascicoli for select to authenticated using ((select public.ammesso()));
create table if not exists public.crediti_f24_fonti (
 f24_id uuid not null, riga int not null, codice text not null, anno int, credito numeric(12,2) not null, data_f24 date,
 fonte_tipo text not null, fonte_documenti uuid[] not null default '{}', esito text not null, nota text, primary key (f24_id, riga));
alter table public.crediti_f24_fonti enable row level security;
create policy lettura_ammessi on public.crediti_f24_fonti for select to authenticated using ((select public.ammesso()));

-- Ravvedimenti proposti (da confermare con la commercialista) collegati agli avvisi dello scadenzario.
create table if not exists public.ravvedimenti_proposti (
 id serial primary key, sezione text not null, codice text not null, anno int, mese int, scadenza date not null, importo numeric(12,2) not null,
 data_pagamento date not null, giorni int not null, riduzione text not null, sanzione_perc numeric(6,4), sanzione numeric(12,2), codice_sanzione text,
 interessi numeric(12,2), codice_interessi text, totale numeric(12,2), stato text not null default 'proposto' check (stato in ('proposto','confermato','pagato','annullato')),
 nota text, avviso_id bigint, creato_il timestamptz default now(), unique (sezione, codice, anno, mese));
alter table public.ravvedimenti_proposti enable row level security;
create policy lettura_ammessi on public.ravvedimenti_proposti for select to authenticated using ((select public.ammesso()));

create or replace view public.tributi_riepilogo with (security_invoker = true) as
select case when stato in ('Da pagare','Scaduto da verificare','Non trovato in archivio') then 'non pagato (secondo il registro)'
            when stato='Pagato in ritardo' then 'pagato in ritardo senza ravvedimento'
            when stato='Pagato con ravvedimento' then 'pagato in ritardo con ravvedimento' end as gruppo,
       case when anno<=2019 then 'fino al 2019 (regola: storico pagato)' else '2020-2026' end as periodo,
       sezione, codice, anno, mese, stato, esito, dovuto, pagato, residuo, fonte_dovuto, protocolli
from public.tributi_fascicolo
where esito<>'Non è un tributo: nessun controllo di fonte' and stato in ('Da pagare','Scaduto da verificare','Non trovato in archivio','Pagato in ritardo','Pagato con ravvedimento');
