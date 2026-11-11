-- DA APPLICARE (preparata, in attesa del via del titolare).
-- Lotti, primo passo: fornitori di merce, dizionario dei nomi nostri e coda «da associare».
--
-- Come funziona
-- 1. Ogni fornitore delle fatture ricevute entra in lotti_fornitori come «da_decidere».
--    Il titolare segna «merce» (vende merce per la produzione) o «non_merce» (bollette, servizi, affitti…).
-- 2. Ogni prodotto diverso di un fornitore (stessa descrizione pulita) è un articolo_fornitore.
--    La descrizione si pulisce solo di ciò che cambia da una consegna all'altra: spazi e a capo,
--    «// …» in coda, «LOTTO …» in coda, e «L.<codice con - o />» (lotto del fornitore, es.
--    «Zucchine L.0950-04/21-000040IT», «Arance succo L.001.146.240722.2»).
--    «L.25» e «L.1.5» restano: sono la misura (litri).
-- 3. La coda «da associare» mostra gli articoli dei fornitori di merce non ancora associati.
--    Le proposte di nome nostro sono a parola intera (tutte le parole del nome stanno nella
--    descrizione), mai per somiglianza.
-- 4. Quando arriva una fattura nuova, le sue righe entrano da sole (trigger su fatture_righe).
--    Un fornitore nuovo entra «da_decidere» e compare in testa.
-- Le righe senza importo (righe di commento, riferimenti DDT) non sono prodotti e non entrano.
-- Il magazzino (carichi dal 1° settembre 2026) è il passo successivo: qui non si scarica niente.

create table public.lotti_fornitori (
  soggetto_id uuid primary key references public.soggetti(id),
  stato text not null default 'da_decidere' check (stato in ('da_decidere', 'merce', 'non_merce')),
  deciso_il timestamptz,
  deciso_da text,
  creato_il timestamptz not null default now()
);

create table public.nomi_nostri (
  id uuid primary key default gen_random_uuid(),
  nome text not null check (btrim(nome) <> ''),
  creato_da text,
  creato_il timestamptz not null default now()
);
create unique index nomi_nostri_nome_unico on public.nomi_nostri (lower(btrim(nome)));

create table public.articoli_fornitore (
  id uuid primary key default gen_random_uuid(),
  soggetto_id uuid not null references public.soggetti(id),
  chiave text not null,                 -- descrizione pulita: identifica il prodotto del fornitore
  descrizione text not null,            -- come scritta nell'ultima fattura (pulita di spazi)
  unita_misura text,                    -- dell'ultima fattura
  stato text not null default 'da_associare' check (stato in ('da_associare', 'associato', 'escluso')),
  nome_nostro_id uuid references public.nomi_nostri(id),
  prima_data date not null,
  ultima_data date not null,
  righe int not null default 0,
  deciso_il timestamptz,
  deciso_da text,
  unique (soggetto_id, chiave),
  check ((stato = 'associato') = (nome_nostro_id is not null))
);
create index on public.articoli_fornitore (stato, soggetto_id);

alter table public.lotti_fornitori enable row level security;
alter table public.nomi_nostri enable row level security;
alter table public.articoli_fornitore enable row level security;
create policy lettura_ammessi on public.lotti_fornitori for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.nomi_nostri for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.articoli_fornitore for select to authenticated using ((select public.ammesso()));

-- Descrizione pulita (chiave del prodotto)
create or replace function public.lotti_chiave(p text) returns text
language sql immutable set search_path = '' as $$
  select nullif(btrim(regexp_replace(
           regexp_replace(
             regexp_replace(
               regexp_replace(upper(coalesce(p, '')), '\s+', ' ', 'g'),
             '\s*//.*$', ''),
           '\s+LOTTO\M.*$', ''),
         '\s+L\.\s?(\S*[-/]\S*|\S*\.\S*\.\S*)(\s.*)?$', '')), '')
$$;

-- Registra una riga di fattura ricevuta tra gli articoli del fornitore
create or replace function public.lotti_registra_riga(p_riga bigint) returns void
language plpgsql security definer set search_path = '' as $$
declare r record; v_chiave text;
begin
  select fr.descrizione, fr.unita_misura, fr.prezzo_totale, f.data, f.soggetto_id, f.verso
    into r
  from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id where fr.id = p_riga;
  if not found or r.verso <> 'ricevuta' or r.soggetto_id is null or coalesce(r.prezzo_totale, 0) = 0 then return; end if;
  v_chiave := public.lotti_chiave(r.descrizione);
  if v_chiave is null then return; end if;
  insert into public.lotti_fornitori(soggetto_id) values (r.soggetto_id) on conflict do nothing;
  insert into public.articoli_fornitore(soggetto_id, chiave, descrizione, unita_misura, prima_data, ultima_data, righe)
  values (r.soggetto_id, v_chiave, btrim(regexp_replace(r.descrizione, '\s+', ' ', 'g')), r.unita_misura, r.data, r.data, 1)
  on conflict (soggetto_id, chiave) do update set
    righe = public.articoli_fornitore.righe + 1,
    prima_data = least(public.articoli_fornitore.prima_data, excluded.prima_data),
    ultima_data = greatest(public.articoli_fornitore.ultima_data, excluded.ultima_data),
    descrizione = case when excluded.ultima_data >= public.articoli_fornitore.ultima_data then excluded.descrizione else public.articoli_fornitore.descrizione end,
    unita_misura = case when excluded.ultima_data >= public.articoli_fornitore.ultima_data then excluded.unita_misura else public.articoli_fornitore.unita_misura end;
end $$;
revoke execute on function public.lotti_registra_riga(bigint) from public, anon, authenticated;

create or replace function public.lotti_trigger_riga() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform public.lotti_registra_riga(new.id);
  return new;
end $$;
revoke execute on function public.lotti_trigger_riga() from public, anon, authenticated;
create trigger lotti_nuova_riga after insert on public.fatture_righe
  for each row execute function public.lotti_trigger_riga();

-- Riempimento iniziale con tutte le fatture già lette (servono al dizionario)
insert into public.lotti_fornitori(soggetto_id)
select distinct f.soggetto_id from public.fatture f where f.verso = 'ricevuta' and f.soggetto_id is not null
on conflict do nothing;

insert into public.articoli_fornitore(soggetto_id, chiave, descrizione, unita_misura, prima_data, ultima_data, righe)
select soggetto_id, chiave,
       (array_agg(descrizione order by data desc))[1], (array_agg(unita_misura order by data desc))[1],
       min(data), max(data), count(*)
from (
  select f.soggetto_id, public.lotti_chiave(fr.descrizione) as chiave,
         btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione, fr.unita_misura, f.data
  from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id
  where f.verso = 'ricevuta' and f.soggetto_id is not null and coalesce(fr.prezzo_totale, 0) <> 0
) x where chiave is not null
group by soggetto_id, chiave
on conflict (soggetto_id, chiave) do nothing;

-- Proposte di nome nostro: tutte le parole del nome (almeno 3 lettere) stanno nella descrizione, a parola intera
create or replace function public.lotti_proposte(p_chiave text) returns text[]
language sql stable set search_path = '' as $$
  select coalesce(array_agg(n.nome order by length(n.nome) desc), '{}')
  from public.nomi_nostri n
  where not exists (
    select 1 from regexp_split_to_table(upper(n.nome), '[^A-ZÀ-Ù0-9]+') w
    where length(w) >= 3 and p_chiave !~ ('\m' || w || '\M'))
    and exists (select 1 from regexp_split_to_table(upper(n.nome), '[^A-ZÀ-Ù0-9]+') w where length(w) >= 3)
$$;

-- Elenchi per le pagine
create view public.lotti_fornitori_elenco with (security_invoker = true) as
select lf.soggetto_id, s.denominazione, s.partita_iva, lf.stato, lf.deciso_il,
       count(a.id) as prodotti, sum(a.righe) as righe, max(a.ultima_data) as ultima_fattura,
       count(a.id) filter (where a.stato = 'da_associare') as da_associare,
       (array_agg(a.descrizione order by a.righe desc))[1:3] as esempi
from public.lotti_fornitori lf join public.soggetti s on s.id = lf.soggetto_id
left join public.articoli_fornitore a on a.soggetto_id = lf.soggetto_id
group by lf.soggetto_id, s.denominazione, s.partita_iva, lf.stato, lf.deciso_il;

create view public.lotti_coda with (security_invoker = true) as
select a.id, a.soggetto_id, s.denominazione as fornitore, a.descrizione, a.unita_misura, a.prima_data, a.ultima_data, a.righe,
       public.lotti_proposte(a.chiave) as proposte
from public.articoli_fornitore a
join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
join public.soggetti s on s.id = a.soggetto_id
where a.stato = 'da_associare';

create view public.lotti_dizionario with (security_invoker = true) as
select n.id, n.nome, count(a.id) as prodotti, count(distinct a.soggetto_id) as fornitori,
       coalesce(jsonb_agg(jsonb_build_object('fornitore', s.denominazione, 'descrizione', a.descrizione, 'ultima', a.ultima_data)
                order by a.ultima_data desc) filter (where a.id is not null), '[]') as articoli
from public.nomi_nostri n
left join public.articoli_fornitore a on a.nome_nostro_id = n.id
left join public.soggetti s on s.id = a.soggetto_id
group by n.id, n.nome;

-- Azioni dalla pagina: solo per gli utenti ammessi
create or replace function public.lotti_segna_fornitore(p_soggetto uuid, p_stato text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_stato not in ('da_decidere', 'merce', 'non_merce') then raise exception 'stato non valido'; end if;
  update public.lotti_fornitori set stato = p_stato, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where soggetto_id = p_soggetto;
end $$;

create or replace function public.lotti_associa(p_articolo uuid, p_nome_nostro uuid default null, p_nuovo_nome text default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_nome_nostro is not null then v_id := p_nome_nostro;
  elsif nullif(btrim(p_nuovo_nome), '') is not null then
    select id into v_id from public.nomi_nostri where lower(btrim(nome)) = lower(btrim(p_nuovo_nome));
    if v_id is null then
      insert into public.nomi_nostri(nome, creato_da) values (btrim(p_nuovo_nome), auth.jwt()->>'email') returning id into v_id;
    end if;
  else raise exception 'manca il nome nostro';
  end if;
  update public.articoli_fornitore set stato = 'associato', nome_nostro_id = v_id, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = p_articolo;
  return v_id;
end $$;

create or replace function public.lotti_escludi(p_articolo uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.articoli_fornitore set stato = 'escluso', nome_nostro_id = null, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = p_articolo;
end $$;

-- Per rimettere in coda un articolo associato o escluso per sbaglio
create or replace function public.lotti_rimetti_in_coda(p_articolo uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.articoli_fornitore set stato = 'da_associare', nome_nostro_id = null, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = p_articolo;
end $$;

revoke execute on function public.lotti_segna_fornitore(uuid, text), public.lotti_associa(uuid, uuid, text),
  public.lotti_escludi(uuid), public.lotti_rimetti_in_coda(uuid) from public, anon;
grant execute on function public.lotti_segna_fornitore(uuid, text), public.lotti_associa(uuid, uuid, text),
  public.lotti_escludi(uuid), public.lotti_rimetti_in_coda(uuid) to authenticated;
