-- 0438: viste di lettura per Carnet, Registro assegni, Prima nota provvisoria assegni, salti e serie rilevate; archivio privato delle foto (19/11/2026).

-- Il nuovo carnet «adotta» i numeri già visti solo in banca (scheda «rilevato da banca») invece di dare errore; vieta invece i numeri già in un altro carnet.
create or replace function public.assegni_carnet_crea(p_conto uuid, p_nome text, p_prefisso text, p_primo text, p_quantita integer default null, p_ultimo text default null, p_apertura date default current_date, p_nota text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; w integer; q integer; v_pre text := coalesce(p_prefisso, ''); v_primo bigint; v_ult text; v_dup text;
begin
  perform public.assegni_controllo();
  if p_primo is null or p_primo !~ '^\d+$' then raise exception 'Il primo numero deve avere solo cifre (con gli zeri iniziali)'; end if;
  w := length(p_primo); v_primo := p_primo::bigint;
  if p_ultimo is not null and p_ultimo <> '' then
    if p_ultimo !~ '^\d+$' then raise exception 'L''ultimo numero deve avere solo cifre'; end if;
    q := (p_ultimo::bigint - v_primo + 1)::integer;
  else q := p_quantita; end if;
  if q is null or q < 1 or q > 500 then raise exception 'Quantità non valida (da 1 a 500 moduli)'; end if;
  v_ult := v_pre || lpad((v_primo + q - 1)::text, w, '0');
  select numero into v_dup from public.assegni a
   where a.numero in (select v_pre || lpad((v_primo + g)::text, w, '0') from generate_series(0, q - 1) g) and (a.carnet_id is not null or a.origine <> 'banca') limit 1;
  if v_dup is not null then raise exception 'Il numero % esiste già in un altro carnet: nessun numero può esistere due volte', v_dup; end if;
  insert into public.assegni_carnet (conto_id, nome, prefisso, primo_numero, larghezza, quantita, ultimo_numero, data_apertura, nota, creato_da)
  values (p_conto, p_nome, v_pre, p_primo, w, q, v_ult, p_apertura, p_nota, coalesce(nullif(auth.jwt() ->> 'email', ''), 'titolare')) returning id into v_id;
  perform set_config('assegni.motivo', 'inserito nel carnet ' || p_nome, true);
  update public.assegni set carnet_id = v_id, carnet = p_nome, conto_id = coalesce(conto_id, p_conto)
   where numero in (select v_pre || lpad((v_primo + g)::text, w, '0') from generate_series(0, q - 1) g) and origine = 'banca' and carnet_id is null;
  insert into public.assegni (numero, stato, stato_ciclo, carnet, carnet_id, conto_id, origine)
  select v_pre || lpad((v_primo + g)::text, w, '0'), 'compilato', 'disponibile', p_nome, v_id, p_conto, 'carnet' from generate_series(0, q - 1) g
   where not exists (select 1 from public.assegni x where x.numero = v_pre || lpad((v_primo + g)::text, w, '0'));
  return v_id;
end $$;

-- Registro assegni
create or replace view public.assegni_registro with (security_invoker = true) as
select a.id, a.numero, a.carnet, a.carnet_id, a.conto_id,
       (select right(c.iban, 6) from public.conti c where c.id = a.conto_id) as conto,
       a.stato_ciclo, a.origine, a.data_compilazione, a.data_emissione, a.beneficiario, a.importo, a.causale, a.soggetto_id, s.denominazione as fornitore,
       fl.fatture, fl.fatture_ids, coalesce(fl.quota, 0) as quota_assegnata, fl.residuo as residuo_fattura,
       (select string_agg(f.numero, ', ' order by f.data) from public.banca_collegamenti k join public.fatture f on f.id = k.fattura_id where k.movimento_id = a.movimento_id and k.annullato_il is null) as fatture_banca,
       (a.foto_fronte is not null) as foto_presente, a.foto_fronte, a.foto_retro,
       case when a.stato_ciclo = 'pagato_riconciliato' then 'riconciliato'
            when a.origine = 'banca' then 'rilevato da banca'
            when a.stato_ciclo = 'da_verificare' then 'da verificare'
            when a.stato_ciclo in ('in_attesa_banca','documento_mancante','emesso','provvisorio','candidato_bancario') then 'in attesa banca'
            else 'non applicabile' end as stato_bancario,
       a.data_addebito, a.movimento_id, mb.descrizione as movimento_descrizione,
       case when a.data_emissione is not null then current_date - a.data_emissione end as giorni_da_emissione,
       sost.numero as sostituisce_numero, sub.numero as sostituito_da_numero,
       (select count(*) from public.assegni_storico h where h.assegno_id = a.id) as n_storico,
       a.nota, a.motivo_annullo
from public.assegni a
left join public.soggetti s on s.id = a.soggetto_id
left join public.movimenti_banca mb on mb.id = a.movimento_id
left join public.assegni sost on sost.id = a.sostituisce_id
left join public.assegni sub on sub.id = a.sostituito_da_id
left join lateral (
  select string_agg(f.numero, ', ' order by f.data) as fatture, array_agg(f.id) as fatture_ids, sum(af.importo) as quota,
         sum(f.totale - greatest(coalesce(q.quote, 0), coalesce(bc.coll, 0))) as residuo
  from public.assegni_fatture af join public.fatture f on f.id = af.fattura_id
  left join lateral (select sum(af2.importo) as quote from public.assegni_fatture af2 join public.assegni a2 on a2.id = af2.assegno_id
                     where af2.fattura_id = f.id and a2.stato_ciclo not in ('annullato','stornato','respinto','sostituito')) q on true
  left join lateral (select sum(k.importo) as coll from public.banca_collegamenti k where k.fattura_id = f.id and k.annullato_il is null) bc on true
  where af.assegno_id = a.id) fl on true;

-- Riepilogo per carnet, con le quattro grandezze tenute separate: disposto, addebitato, stornato, aperto
create or replace view public.assegni_carnet_riepilogo with (security_invoker = true) as
select c.id as carnet_id, c.nome, c.conto_id, (select right(k.iban, 6) from public.conti k where k.id = c.conto_id) as conto, c.stato, c.prefisso, c.primo_numero, c.ultimo_numero, c.quantita, c.data_apertura,
       c.foto_copertina, c.foto_pagina_iniziale,
       count(a.id) as moduli_presenti,
       c.quantita - count(a.id) as moduli_mancanti,
       count(*) filter (where a.stato_ciclo = 'disponibile') as disponibili,
       count(*) filter (where a.importo is not null and a.stato_ciclo not in ('annullato','disponibile')) as compilati,
       count(*) filter (where a.data_emissione is not null and a.stato_ciclo not in ('annullato')) as emessi,
       count(*) filter (where a.stato_ciclo = 'pagato_riconciliato') as riconciliati,
       count(*) filter (where a.stato_ciclo = 'annullato') as annullati,
       count(*) filter (where a.stato_ciclo in ('stornato','respinto')) as stornati_respinti,
       coalesce(sum(a.importo) filter (where a.importo is not null and a.stato_ciclo not in ('annullato','disponibile')), 0) as totale_compilato,
       coalesce(sum(a.importo) filter (where a.stato_ciclo in ('in_attesa_banca','documento_mancante','emesso','provvisorio','candidato_bancario') and a.data_emissione is not null), 0) as disposto,
       coalesce(sum(a.importo) filter (where a.stato_ciclo = 'pagato_riconciliato'), 0) as addebitato,
       coalesce(sum(a.importo) filter (where a.stato_ciclo = 'annullato'), 0) as annullato,
       coalesce(sum(a.importo) filter (where a.stato_ciclo in ('stornato','respinto')), 0) as stornato,
       count(*) filter (where a.stato_ciclo in ('in_attesa_banca','documento_mancante','emesso','provvisorio','candidato_bancario','da_verificare')) as aperti,
       coalesce(sum(a.importo) filter (where a.stato_ciclo in ('in_attesa_banca','documento_mancante','emesso','provvisorio','candidato_bancario','da_verificare')), 0) as aperto_importo,
       coalesce((select sum(r.residuo_fattura) from public.assegni_registro r where r.carnet_id = c.id and r.residuo_fattura is not null), 0) as residuo_fatture_collegate
from public.assegni_carnet c left join public.assegni a on a.carnet_id = c.id
group by c.id;

-- Saldo progressivo per carnet (e per i numeri senza carnet): disposto alla data di emissione, addebitato alla data bancaria, stornato
create or replace view public.assegni_saldo_progressivo with (security_invoker = true) as
with e as (
  select carnet_id, data_emissione as data, 'disposto'::text as grandezza, importo from public.assegni where data_emissione is not null and importo is not null and stato_ciclo not in ('annullato','disponibile')
  union all select carnet_id, data_addebito, 'addebitato', importo from public.assegni where stato_ciclo in ('pagato_riconciliato','stornato','respinto') and data_addebito is not null and importo is not null
)
select carnet_id, data, grandezza, importo, sum(importo) over (partition by carnet_id, grandezza order by data, importo rows between unbounded preceding and current row) as progressivo
from e;

-- Candidati bancari senza numero coincidente: stesso conto, stesso importo, da un giorno prima dell'emissione a 120 giorni dopo
create or replace view public.assegni_candidati_banca with (security_invoker = true) as
select a.id as assegno_id, a.numero, m.id as movimento_id, m.data_contabile as data, abs(m.importo) as importo, left(m.descrizione, 120) as descrizione
from public.assegni a
join public.movimenti_banca m on m.importo < 0 and abs(m.importo) = a.importo and m.descrizione ~* 'ASSEGN'
  and m.data_contabile between a.data_emissione - 1 and a.data_emissione + 120 and (a.conto_id is null or m.conto_id = a.conto_id)
where a.origine = 'carnet' and a.stato_ciclo in ('in_attesa_banca','documento_mancante','emesso','provvisorio','candidato_bancario','da_verificare') and a.data_emissione is not null and a.importo is not null
  and not exists (select 1 from public.assegni_riconciliazioni x where x.movimento_id = m.id and x.esito in ('certo','confermato','rilevato_da_banca'));

-- Prima nota provvisoria: impegni già disposti e non ancora trovati in banca (non incide sul saldo reale)
create or replace view public.assegni_prima_nota_provvisoria with (security_invoker = true) as
select r.id, r.numero, r.data_emissione, r.beneficiario, r.importo, coalesce(r.fatture, r.fatture_banca) as fatture, r.foto_presente, r.stato_ciclo, r.giorni_da_emissione,
       case when exists (select 1 from public.assegni_riconciliazioni x where x.assegno_id = r.id and x.esito = 'ambiguo') then 'candidata'
            when exists (select 1 from public.assegni_candidati_banca cb where cb.assegno_id = r.id) then 'candidata'
            else 'mancante' end as prova_bancaria,
       r.carnet, r.conto
from public.assegni_registro r
where r.origine = 'carnet' and r.data_emissione is not null and r.stato_ciclo in ('in_attesa_banca','documento_mancante','emesso','provvisorio','candidato_bancario','da_verificare');

-- Salti: moduli ancora «disponibili» con un numero più basso di uno già usato (modulo saltato o fuori sequenza)
create or replace view public.assegni_salti with (security_invoker = true) as
select a.carnet_id, c.nome, a.numero, 'modulo saltato: ci sono numeri più alti già usati'::text as segnalazione
from public.assegni a join public.assegni_carnet c on c.id = a.carnet_id
where a.stato_ciclo = 'disponibile'
  and exists (select 1 from public.assegni b where b.carnet_id = a.carnet_id and b.stato_ciclo <> 'disponibile' and b.numero > a.numero)
union all
select null, null, b.numero, 'numero usato in banca ' || b.volte || ' volte'
from public.assegni_banca b where b.volte > 1;

-- Serie di numeri visti in banca (isole di numeri vicini): aiutano a creare i carnet storici
create or replace view public.assegni_serie_rilevate with (security_invoker = true) as
with n as (
  select a.numero, a.numero::bigint as num, a.importo, a.data_addebito, a.conto_id, a.carnet_id from public.assegni a where a.origine = 'banca' and a.numero ~ '^\d+$'
), l as (
  select n.*, lag(num) over (order by num) as prec from n
), g as (
  select l.*, sum(case when prec is null or num - prec > 50 then 1 else 0 end) over (order by num) as serie from l
)
select serie, min(numero) as primo, max(numero) as ultimo, count(*) as assegni_in_banca, (max(num) - min(num) + 1) as moduli_nella_serie,
       min(data_addebito) as dal, max(data_addebito) as al, sum(importo) as totale, bool_and(carnet_id is not null) as in_carnet
from g group by serie;

-- Archivio privato delle foto (fronte, retro, copertina): solo chi è ammesso
insert into storage.buckets (id, name, public) values ('assegni', 'assegni', false) on conflict (id) do nothing;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'assegni_lettura') then
    create policy assegni_lettura on storage.objects for select to authenticated using (bucket_id = 'assegni' and (select public.ammesso()));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'assegni_inserimento') then
    create policy assegni_inserimento on storage.objects for insert to authenticated with check (bucket_id = 'assegni' and (select public.ammesso()));
  end if;
end $$;
