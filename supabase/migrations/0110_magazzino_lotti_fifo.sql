-- Lotti › Magazzino (regole del vecchio gestionale, §8 «Magazzino e FIFO»):
--  • la giacenza nasce dalle righe delle fatture di FORNITORI DI MERCE dal 1° settembre 2026; ogni riga è un lotto identificato da numero fattura + data + fornitore; se la riga porta un lotto del fornitore («LOTTO …», «L.…») si conserva;
--  • un solo motore di scarico (magazzino_scarica, 0111): quantità strettamente positiva e finita; FIFO sul lotto con la data fattura più vecchia tra tutti i fornitori dello stesso nome nostro e della stessa unità;
--    solo acquisti recenti (un mese per uova, latte e latticini; tre mesi per gli altri alimenti: decisione del titolare 04/11/2026);
--  • se la quantità supera la giacenza: errore con la quantità disponibile, nessun movimento parziale, mai giacenza sotto zero;
--  • ogni scarico lascia un movimento con lotto, quantità, unità, operatore, data e ora, origine e metodo; lo stesso comando (chiave) non scarica due volte;
--  • unità diverse non si sommano né si convertono senza regola (la conversione dei confezionamenti X6, X12… è un passo successivo).
create table if not exists public.magazzino_movimenti (
  id bigserial primary key,
  riga_id bigint not null references public.fatture_righe (id),
  tipo text not null default 'scarico' check (tipo in ('scarico','storno')),
  quantita numeric(14,3) not null check (quantita > 0),
  unita text,
  metodo text not null default 'fifo' check (metodo in ('fifo','manuale')),
  origine text not null,
  chiave uuid,
  operatore text,
  creato_il timestamptz not null default now()
);
create index if not exists magazzino_movimenti_riga on public.magazzino_movimenti (riga_id);
create unique index if not exists magazzino_movimenti_chiave on public.magazzino_movimenti (chiave, riga_id) where chiave is not null and tipo = 'scarico';
alter table public.magazzino_movimenti enable row level security;
create policy lettura_ammessi on public.magazzino_movimenti for select to authenticated using (public.ammesso());
revoke all on public.magazzino_movimenti from anon;
grant select on public.magazzino_movimenti to authenticated;

create or replace function public.lotti_codice_fornitore(p text) returns text
language sql immutable set search_path = '' as $$
  select nullif(coalesce(
    substring(upper(coalesce(p, '')) from 'LOTTO\s*(?:N[°.]?R?\.?)?\s*([A-Z0-9][A-Z0-9./-]*)'),
    substring(upper(coalesce(p, '')) from '\sL\.\s?(\S*[-/]\S*|\S*\.\S*\.\S*)')), '')
$$;

create or replace view public.magazzino_lotti with (security_invoker = true) as
select fr.id as riga_id, f.id as fattura_id, f.numero, f.data as data_fattura, s.id as soggetto_id, s.denominazione as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione, nn.id as nome_nostro_id, nn.nome as nome_nostro,
       public.lotti_codice_fornitore(fr.descrizione) as lotto_fornitore,
       (f.numero || ' · ' || to_char(f.data, 'DD/MM/YYYY') || ' · ' || s.denominazione) as lotto,
       fr.quantita as carico, fr.unita_misura as unita,
       coalesce(m.scaricato, 0) as scaricato, fr.quantita - coalesce(m.scaricato, 0) as giacenza
from public.fatture_righe fr
join public.fatture f on f.id = fr.fattura_id
join public.soggetti s on s.id = f.soggetto_id
join public.lotti_fornitori lf on lf.soggetto_id = f.soggetto_id and lf.stato = 'merce'
left join public.articoli_fornitore af on af.soggetto_id = f.soggetto_id and af.chiave = public.lotti_chiave(fr.descrizione)
left join public.nomi_nostri nn on nn.id = af.nome_nostro_id
left join (select riga_id, sum(case when tipo = 'storno' then -quantita else quantita end) as scaricato from public.magazzino_movimenti group by riga_id) m on m.riga_id = fr.id
where f.verso = 'ricevuta' and f.data >= date '2026-09-01' and not coalesce(f.nota_credito, false)
  and coalesce(fr.prezzo_totale, 0) <> 0 and coalesce(fr.quantita, 0) > 0 and coalesce(af.stato, 'da_associare') <> 'escluso';
grant select on public.magazzino_lotti to authenticated;
revoke all on public.magazzino_lotti from anon;

-- Sintesi per nome nostro e unità (la vista che vede chi preleva: una riga per prodotto; i lotti sotto restano).
create or replace view public.magazzino_giacenze with (security_invoker = true) as
select nome_nostro_id, nome_nostro, unita, sum(giacenza) as giacenza, count(*) filter (where giacenza > 0) as lotti, min(data_fattura) filter (where giacenza > 0) as piu_vecchio
from public.magazzino_lotti where nome_nostro_id is not null group by nome_nostro_id, nome_nostro, unita;
grant select on public.magazzino_giacenze to authenticated;
revoke all on public.magazzino_giacenze from anon;
