-- 0615 (applicata come «rateizzi_riscossione» il 22/11/2026; numero scelto dopo la 0611 albero_relazioni): piani di rateizzazione della riscossione (Equitalia / Agenzia delle entrate-Riscossione), rata per rata.
-- Titolare 22/11/2026: la rateizzazione 396164 aveva solo la lettera letta, le 72 rate non erano nel gestionale
-- e non c'era nessun collegamento ai pagamenti (bollettino RAV, banca, F24). Le rate si leggono dal CONTENUTO
-- della lettera di accoglimento (documenti_testo), mai dal nome del file. Nessun collegamento si scrive da solo:
-- il pagamento si collega dopo aver visto il documento (funzione riscossione_collega_rata).

-- Albero delle relazioni: prima si scrivono le tabelle e i legami, poi si creano (regola del database).
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values
  ('riscossione_rateizzi', 'Fisco e tributi', 'dati', 'Piano di rateizzazione della riscossione, letto dalla lettera di accoglimento'),
  ('riscossione_rate', 'Fisco e tributi', 'dati', 'Una riga per rata del piano; il pagamento si collega solo dopo aver visto il documento')
on conflict (tabella) do nothing;
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('riscossione_rateizzi', 'documento_id', 'documenti', 'id', 'chiave esterna'),
  ('riscossione_rate', 'protocollo', 'riscossione_rateizzi', 'protocollo', 'chiave esterna'),
  ('riscossione_rate', 'movimento_id', 'movimenti_banca', 'id', 'chiave esterna'),
  ('riscossione_rate', 'f24_id', 'f24', 'id', 'chiave esterna'),
  ('riscossione_rate', 'ricevuta_documento_id', 'documenti', 'id', 'chiave esterna')
on conflict do nothing;

create table if not exists public.riscossione_rateizzi (
  protocollo text primary key,
  ente text not null default 'Agenzia delle entrate-Riscossione (ex Equitalia)',
  data_istanza date,
  data_accoglimento date,
  n_rate int not null,
  importo_rateizzato numeric(12,2) not null,
  di_cui_ruolo numeric(12,2),
  di_cui_mora numeric(12,2),
  di_cui_compensi numeric(12,2),
  cartelle text[] not null default '{}',
  documento_id uuid references public.documenti(id),
  note text,
  letto_il timestamptz not null default now()
);

create table if not exists public.riscossione_rate (
  protocollo text not null references public.riscossione_rateizzi(protocollo),
  n int not null,
  scadenza date not null,
  quota_capitale numeric(12,2) not null default 0,
  quota_mora numeric(12,2) not null default 0,
  quota_interessi numeric(12,2) not null default 0,
  quota_compensi numeric(12,2) not null default 0,
  spese numeric(12,2) not null default 0,
  importo numeric(12,2) not null,
  stato text not null default 'da_associare' check (stato in ('da_associare','pagata')),
  pagata_il date,
  importo_pagato numeric(12,2),
  via text check (via in ('banca','f24','bollettino','cassa','altro')),
  movimento_id bigint references public.movimenti_banca(id),
  f24_id uuid references public.f24(id),
  ricevuta_documento_id uuid references public.documenti(id),
  nota text,
  collegata_il timestamptz,
  primary key (protocollo, n)
);

alter table public.riscossione_rateizzi enable row level security;
alter table public.riscossione_rate enable row level security;
create policy lettura_ammessi on public.riscossione_rateizzi for select using ((select public.ammesso()));
create policy lettura_ammessi on public.riscossione_rate for select using ((select public.ammesso()));
grant select on public.riscossione_rateizzi, public.riscossione_rate to authenticated;

-- lettura dei piani dal contenuto delle lettere di accoglimento (stesso formato Equitalia/AdeR a «rata variabile crescente»)
create or replace function public.riscossione_leggi_piani()
returns table(protocollo text, esito text)
language plpgsql security definer set search_path = public as $fn$
declare
  r record; t text; v_doc uuid; v_compl numeric; v_nrate int; v_righe int; v_somma numeric;
  v_prima text[]; v_cap numeric; v_mora numeric; v_dil numeric; v_comp numeric; v_spese numeric; v_dir numeric;
  v_imp1 numeric; v_scad1 date; v_ruolo numeric; v_moratot numeric; v_comptot numeric;
  v_cartelle text[]; v_istanza date; v_acc date; v_distinti int;
  pat text := '(?m)^(\d{1,3})\s+(\d{2}/\d{2}/\d{4})\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)';
begin
  for r in select distinct l.codice_rateizzazione as prot
           from public.letture_riscossione l
           where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione ~ '^\d+$'
           order by 1
  loop
    protocollo := r.prot;
    if exists (select 1 from public.riscossione_rateizzi x where x.protocollo = r.prot) then
      esito := 'già caricato'; return next; continue;
    end if;
    select count(distinct substring(dt.testo from '(?i)Importo complessivo rateizzato:?\s*€\s*([\d.,'']+)')), min(d.id::text)::uuid
      into v_distinti, v_doc
      from public.letture_riscossione l join public.documenti d on d.id = l.documento_id
      join public.documenti_testo dt on dt.documento_id = d.id
      where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione = r.prot;
    if v_distinti > 1 then
      esito := 'documenti diversi con importi diversi: da guardare'; return next; continue;
    end if;
    select dt.testo into t from public.documenti_testo dt where dt.documento_id = v_doc;
    v_compl := replace(replace(replace(substring(t from '(?i)Importo complessivo rateizzato:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_ruolo := replace(replace(replace(substring(t from '(?i)iscritto a ruolo:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_moratot := replace(replace(replace(substring(t from '(?i)di cui mora:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_comptot := replace(replace(replace(substring(t from '(?i)compensi di riscossione:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_prima := regexp_match(t, 'Prima Rata\s*€\s*([\d.,'']+)\s+(\d{2}/\d{2}/\d{4})');
    if v_compl is null or v_prima is null then
      esito := 'formato diverso: da leggere a mano'; return next; continue;
    end if;
    v_imp1 := replace(replace(replace(v_prima[1], '''', ''), '.', ''), ',', '.')::numeric;
    v_scad1 := to_date(v_prima[2], 'DD/MM/YYYY');
    v_cap  := replace(replace(replace(substring(t from 'Quota capitale\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_mora := replace(replace(replace(substring(t from 'Quota interessi di mora\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_dil  := replace(replace(replace(substring(t from 'Quota interessi di dilazione\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_comp := replace(replace(replace(substring(t from 'Quota compensi di\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_spese := coalesce(replace(replace(replace(substring(t from 'Spese esecutive\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric, 0);
    v_dir := coalesce(replace(replace(replace(substring(t from 'Diritti di notifica dei\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric, 0);
    select count(*), coalesce(sum(replace(replace(replace((m)[7], '''', ''), '.', ''), ',', '.')::numeric), 0)
      into v_righe, v_somma from regexp_matches(t, pat, 'g') m;
    v_nrate := (select l.numero_rate from public.letture_riscossione l where l.codice_rateizzazione = r.prot and l.sottotipo = 'rateizzazione_accoglimento' and l.numero_rate is not null limit 1);
    if v_cap is null or v_mora is null or v_dil is null or v_comp is null then
      esito := 'prima rata non leggibile'; return next; continue;
    end if;
    if v_righe + 1 <> v_nrate then
      esito := format('righe lette %s ma le rate sono %s', v_righe + 1, v_nrate); return next; continue;
    end if;
    if round(v_cap + v_mora + v_dil + v_comp + v_spese + v_dir, 2) <> v_imp1 then
      esito := 'la prima rata non quadra'; return next; continue;
    end if;
    if round(v_somma + v_imp1, 2) <> v_compl then
      esito := format('somma rate %s diversa dal totale %s', round(v_somma + v_imp1, 2), v_compl); return next; continue;
    end if;
    select coalesce(array_agg(distinct x[1]), '{}') into v_cartelle
      from regexp_matches(substring(t from '(?s)Documento n\.(.*?)Le comunichiamo'), '(\d{17,20})', 'g') x;
    v_istanza := to_date(substring(t from '(?i)protocollo n\.\s*\d+\s+del\s*(\d{2}/\d{2}/\d{4})'), 'DD/MM/YYYY');
    v_acc := to_date(substring(t from '(?i)NAPOLI,\s*(\d{2}/\d{2}/\d{4})'), 'DD/MM/YYYY');
    insert into public.riscossione_rateizzi(protocollo, data_istanza, data_accoglimento, n_rate, importo_rateizzato, di_cui_ruolo, di_cui_mora, di_cui_compensi, cartelle, documento_id)
      values (r.prot, v_istanza, v_acc, v_nrate, v_compl, v_ruolo, v_moratot, v_comptot, v_cartelle, v_doc);
    insert into public.riscossione_rate(protocollo, n, scadenza, quota_capitale, quota_mora, quota_interessi, quota_compensi, spese, importo)
      values (r.prot, 1, v_scad1, v_cap, v_mora, v_dil, v_comp, v_spese + v_dir, v_imp1);
    insert into public.riscossione_rate(protocollo, n, scadenza, quota_capitale, quota_mora, quota_interessi, quota_compensi, importo)
      select r.prot, (m)[1]::int, to_date((m)[2], 'DD/MM/YYYY'),
             replace(replace(replace((m)[3], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[4], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[5], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[6], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[7], '''', ''), '.', ''), ',', '.')::numeric
      from regexp_matches(t, pat, 'g') m;
    esito := format('caricato: %s rate, totale %s', v_nrate, v_compl); return next;
  end loop;
end $fn$;

-- elenco dei piani con lo stato delle rate
create or replace view public.riscossione_rateizzi_elenco with (security_invoker = true) as
select z.protocollo, z.ente, z.data_istanza, z.data_accoglimento, z.n_rate, z.importo_rateizzato, z.cartelle, z.documento_id,
       (select count(*) from public.riscossione_rate r where r.protocollo = z.protocollo and r.stato = 'pagata') as rate_pagate,
       (select count(*) from public.riscossione_rate r where r.protocollo = z.protocollo and r.stato = 'da_associare' and r.scadenza < current_date) as rate_scadute_da_associare,
       (select count(*) from public.riscossione_rate r where r.protocollo = z.protocollo and r.stato = 'da_associare' and r.scadenza >= current_date) as rate_future,
       (select coalesce(sum(r.importo), 0) from public.riscossione_rate r where r.protocollo = z.protocollo) as totale_piano,
       (select min(r.scadenza) from public.riscossione_rate r where r.protocollo = z.protocollo) as prima_scadenza,
       (select max(r.scadenza) from public.riscossione_rate r where r.protocollo = z.protocollo) as ultima_scadenza,
       (select e.ente_creditore from public.riscossione_elenco e where e.ente_creditore is not null and e.numero_atto like z.cartelle[1] || '%' limit 1) as ente_creditore,
       (select array_agg(distinct p.drive_id) from public.letture_riscossione l join public.documenti_posizioni p on p.documento_id = l.documento_id
         where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione = z.protocollo) as drive_piano
from public.riscossione_rateizzi z;

create or replace view public.riscossione_rate_stato with (security_invoker = true) as
select r.*, (r.stato = 'da_associare' and r.scadenza < current_date) as scaduta_senza_pagamento
from public.riscossione_rate r;

grant select on public.riscossione_rateizzi_elenco, public.riscossione_rate_stato to authenticated;

-- candidati al pagamento di una rata: stesso importo (al centesimo) vicino alla scadenza, in tutte le fonti
create or replace function public.riscossione_rata_candidati(p_protocollo text, p_n int)
returns table(fonte text, riferimento text, data date, importo numeric, testo text)
language sql stable security definer set search_path = public as $fn$
  with r as (select * from public.riscossione_rate where protocollo = p_protocollo and n = p_n and public.ammesso())
  select 'banca', b.id::text, b.data_contabile, abs(b.importo), left(regexp_replace(b.descrizione, '\s+', ' ', 'g'), 120)
    from r join public.movimenti_banca b on b.importo < 0 and abs(b.importo) = r.importo and b.data_contabile between r.scadenza - 40 and r.scadenza + 90
  union all
  select 'F24', f.id::text, f.data_versamento, f.totale_debito, 'F24 protocollo ' || coalesce(f.protocollo, '')
    from r join public.f24 f on f.totale_debito = r.importo and f.data_versamento between r.scadenza - 40 and r.scadenza + 90
  union all
  select 'ricevuta', l.documento_id::text, l.data_atto, l.importo_totale, 'ricevuta pagamento ' || coalesce(l.numero_atto, '')
    from r join public.letture_riscossione l on l.sottotipo in ('ricevuta_pagamento_ader', 'pagamento_cbill_banca') and l.importo_totale = r.importo and l.data_atto between r.scadenza - 40 and r.scadenza + 90
  order by 3;
$fn$;

-- collegamento di una rata a un pagamento visto (non si scrive mai da solo)
create or replace function public.riscossione_collega_rata(
  p_protocollo text, p_n int, p_via text, p_pagata_il date, p_importo numeric,
  p_movimento bigint default null, p_f24 uuid default null, p_ricevuta uuid default null, p_nota text default null)
returns text language plpgsql security definer set search_path = public as $fn$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_via not in ('banca','f24','bollettino','cassa','altro') then raise exception 'via non valida'; end if;
  update public.riscossione_rate
     set stato = 'pagata', via = p_via, pagata_il = p_pagata_il, importo_pagato = p_importo,
         movimento_id = p_movimento, f24_id = p_f24, ricevuta_documento_id = p_ricevuta, nota = p_nota, collegata_il = now()
   where protocollo = p_protocollo and n = p_n;
  if not found then raise exception 'rata non trovata'; end if;
  return 'rata ' || p_n || ' del ' || p_protocollo || ' collegata';
end $fn$;

create or replace function public.riscossione_scollega_rata(p_protocollo text, p_n int)
returns text language plpgsql security definer set search_path = public as $fn$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.riscossione_rate
     set stato = 'da_associare', via = null, pagata_il = null, importo_pagato = null, movimento_id = null, f24_id = null,
         ricevuta_documento_id = null, nota = null, collegata_il = null
   where protocollo = p_protocollo and n = p_n;
  return 'rata scollegata';
end $fn$;

grant execute on function public.riscossione_rata_candidati(text, int), public.riscossione_collega_rata(text, int, text, date, numeric, bigint, uuid, uuid, text),
  public.riscossione_scollega_rata(text, int) to authenticated;

-- fonte scritta del dato
insert into public.fonti_dati(chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('rateizzi_riscossione', 'Fisco', 'Rateizzazioni della riscossione (rate)',
  'Lettera di accoglimento dell''istanza (Equitalia / Agenzia delle entrate-Riscossione), con il piano delle rate; arriva per posta o dal portale.',
  'Riscossione e cartelle',
  'Contenuto della lettera (documenti_testo): protocollo, cartelle, importo rateizzato, piano rata per rata. Mai il nome del file. Se la somma delle rate non è uguale al totale della lettera il piano non si carica.',
  array['riscossione_leggi_piani'],
  'riscossione_rateizzi, riscossione_rate',
  'riscossione_rateizzi_elenco, riscossione_rate_stato',
  'Cartelle e avvisi › Rateizzi',
  'Una rata si collega al pagamento solo dopo aver visto il documento: movimento di banca, F24 o ricevuta del bollettino RAV (riscossione_rata_candidati propone gli importi uguali, riscossione_collega_rata scrive il collegamento).')
on conflict (chiave) do update set arriva_da = excluded.arriva_da, si_legge_da = excluded.si_legge_da, tabelle = excluded.tabelle,
  viste = excluded.viste, pagine = excluded.pagine, associazione = excluded.associazione, aggiornato_il = now();
