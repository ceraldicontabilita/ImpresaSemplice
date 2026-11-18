-- 0313: il lotto non fa parte del nome dell'articolo (richiesta del titolare, 18/11/2026: «il lotto dopo la parola va tolto, non devi fondere il nome con il lotto»).
-- Prima: la chiave dell'articolo toglieva «LOTTO …» ma non i codici come «L.372» o «L.242FR120009», e il nome mostrato teneva sempre il lotto.
-- Risultato: lo stesso prodotto con lotti diversi era più articoli (51 articoli doppi) e i nomi mostrati avevano il lotto attaccato.
-- Ora: funzione nome_senza_lotto() (nome pulito), lotto_da_descrizione() (il lotto, a parte), lotti_chiave() che toglie anche i codici L.xxx,
-- articoli doppi uniti (tabella articoli_fornitore_unione per tenere traccia; chi viene unito resta «escluso», nulla si cancella),
-- nome pulito su articoli_fornitore e su ordini_prezzi_ultimi, vista fatture_righe_nome_lotto (nome pulito e lotto di ogni riga ricevuta).
-- Il numero di lotto resta nelle righe di fattura originali e nella vista; il registro dei lotti (tabella lotti) non è toccato.
-- Nessuna parola di cancellazione.

create or replace function public.nome_senza_lotto(p text) returns text language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(
    regexp_replace(
      regexp_replace(
        regexp_replace(coalesce(p, ''), '\s*//.*$', ''),
        '\s+LOTTO\M.*$', '', 'i'),
      '\s+L\.?\s?(?:L\.?\s?)?(\d{3,}(?!\d)(?!\s?(?:mm|cm)\M)\S*|\d{1,3}[-/+]\S*|\d+[A-WYZ]\S*|FATT\S*)(\s.*)?$', '', 'i'),
    '[\s\-–:,;]+$', ''))
$$;

create or replace function public.lotto_da_descrizione(p text) returns text language sql immutable set search_path = '' as $$
  select nullif(btrim(coalesce(
    substring(p from '(?i)\mLOTTO\M[\s:.]*(.*)$'),
    substring(p from '(?i)\s+L\.?\s?(?:L\.?\s?)?((?:\d{3,}(?!\d)(?!\s?(?:mm|cm)\M)|\d{1,3}[-/+]|\d+[A-WYZ]|FATT)\S*(?:\s.*)?)$'))), '')
$$;

create or replace function public.lotti_chiave(p text) returns text language sql immutable set search_path = '' as $$
  select nullif(btrim(regexp_replace(
           regexp_replace(
             regexp_replace(
               regexp_replace(
                 regexp_replace(upper(coalesce(p, '')), '\s+', ' ', 'g'),
               '\s*//.*$', ''),
             '\s+LOTTO\M.*$', ''),
           '\s+L\.\s?(\S*[-/]\S*|\S*\.\S*\.\S*)(\s.*)?$', ''),
         '\s+L\.?\s?(?:L\.?\s?)?(\d{3,}(?!\d)(?!\s?(?:MM|CM)\M)\S*|\d{1,3}[-/+]\S*|\d+[A-WYZ]\S*|FATT\S*)(\s.*)?$', '')), '')
$$;

-- articoli doppi: stesso fornitore e stessa chiave senza lotto
create table if not exists public.articoli_fornitore_unione (
  id uuid primary key, canonico_id uuid not null, chiave_prima text, chiave_dopo text, descrizione_prima text, unito_il timestamptz not null default now()
);
alter table public.articoli_fornitore_unione enable row level security;
create policy lettura_ammessi on public.articoli_fornitore_unione for select using ((select public.ammesso()));

with calc as (
  select a.id, a.soggetto_id, a.chiave, a.stato, a.ultima_data, a.descrizione,
    coalesce(nullif(btrim(regexp_replace(a.chiave, '\s+L\.?\s?(?:L\.?\s?)?(\d{3,}(?!\d)(?!\s?(?:MM|CM)\M)\S*|\d{1,3}[-/+]\S*|\d+[A-WYZ]\S*|FATT\S*)(\s.*)?$', '')), ''), a.chiave) as target
  from public.articoli_fornitore a
), grp as (
  select c.*, row_number() over (partition by soggetto_id, target order by (chiave = target) desc, (stato = 'associato') desc, ultima_data desc nulls last, id) rn,
    count(*) over (partition by soggetto_id, target) n,
    first_value(id) over (partition by soggetto_id, target order by (chiave = target) desc, (stato = 'associato') desc, ultima_data desc nulls last, id) canonico
  from calc c
)
insert into public.articoli_fornitore_unione (id, canonico_id, chiave_prima, chiave_dopo, descrizione_prima)
select id, canonico, chiave, target, descrizione from grp where n > 1 or chiave <> target
on conflict (id) do nothing;

-- 1) il canonico prende statistiche e, se serve, l'associazione degli articoli uniti
with agg as (
  select u.canonico_id, sum(a.righe) righe, min(a.prima_data) prima, max(a.ultima_data) ultima
  from public.articoli_fornitore_unione u join public.articoli_fornitore a on a.id = u.id
  group by u.canonico_id having count(*) > 1
), ass as (
  select distinct on (u.canonico_id) u.canonico_id, a.nome_nostro_id
  from public.articoli_fornitore_unione u join public.articoli_fornitore a on a.id = u.id
  where a.stato = 'associato' and a.nome_nostro_id is not null
  order by u.canonico_id, a.ultima_data desc nulls last
)
update public.articoli_fornitore c
   set righe = agg.righe, prima_data = agg.prima, ultima_data = agg.ultima,
       stato = case when c.stato = 'associato' then c.stato when ass.nome_nostro_id is not null then 'associato' else c.stato end,
       nome_nostro_id = case when c.stato = 'associato' then c.nome_nostro_id else coalesce(ass.nome_nostro_id, c.nome_nostro_id) end,
       deciso_il = case when c.stato <> 'associato' and ass.nome_nostro_id is not null then now() else c.deciso_il end,
       deciso_da = case when c.stato <> 'associato' and ass.nome_nostro_id is not null then 'unione senza lotto 18/11/2026 (associazione ereditata)' else c.deciso_da end
  from agg left join ass on ass.canonico_id = agg.canonico_id
 where c.id = agg.canonico_id;

-- 2) gli altri restano come tracce: esclusi, con la chiave di prima
update public.articoli_fornitore a
   set stato = 'escluso', nome_nostro_id = null, deciso_il = now(),
       deciso_da = 'unito senza il lotto a un altro articolo 18/11/2026 (vedi articoli_fornitore_unione)'
  from public.articoli_fornitore_unione u
 where a.id = u.id and u.id <> u.canonico_id;

-- 3) i canonici prendono la chiave senza lotto
update public.articoli_fornitore a
   set chiave = u.chiave_dopo
  from public.articoli_fornitore_unione u
 where a.id = u.id and u.id = u.canonico_id and a.chiave <> u.chiave_dopo;

-- 4) nome pulito su tutti gli articoli
update public.articoli_fornitore
   set descrizione = public.nome_senza_lotto(descrizione)
 where descrizione is distinct from public.nome_senza_lotto(descrizione) and public.nome_senza_lotto(descrizione) <> '';

-- 5) le nuove righe di fattura registrano il nome senza lotto
do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.lotti_registra_riga(bigint)'::regprocedure);
  if position('nome_senza_lotto' in d) = 0 then
    d := replace(d, $a$btrim(regexp_replace(r.descrizione, '\s+', ' ', 'g'))$a$, $b$public.nome_senza_lotto(btrim(regexp_replace(r.descrizione, '\s+', ' ', 'g')))$b$);
    if position('nome_senza_lotto' in d) = 0 then raise exception 'punto di inserimento non trovato in lotti_registra_riga'; end if;
    execute d;
  end if;
end $mig$;

-- 6) ordini_prezzi_ultimi mostra il nome senza lotto
do $mig$
declare d text;
begin
  d := pg_get_viewdef('public.ordini_prezzi_ultimi'::regclass);
  if position('nome_senza_lotto' in d) = 0 then
    d := replace(d, $a$btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione$a$,
                    $b$public.nome_senza_lotto(btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text))) AS descrizione$b$);
    if position('nome_senza_lotto' in d) = 0 then raise exception 'punto di inserimento non trovato in ordini_prezzi_ultimi'; end if;
    execute 'create or replace view public.ordini_prezzi_ultimi as ' || d;
    execute 'alter view public.ordini_prezzi_ultimi set (security_invoker = true)';
  end if;
end $mig$;

-- 7) nome pulito e lotto di ogni riga di fattura ricevuta
create or replace view public.fatture_righe_nome_lotto with (security_invoker = true) as
select fr.id as riga_id, fr.fattura_id, f.soggetto_id, f.data as data_fattura, f.numero as fattura,
       public.nome_senza_lotto(btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g'))) as nome,
       public.lotto_da_descrizione(btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g'))) as lotto,
       fr.descrizione as descrizione_originale
from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id
where f.verso = 'ricevuta';
