-- La coda decisionale parte dalle fatture ricevute dal 1 gennaio 2026.
-- Le anagrafiche, le fatture storiche e le decisioni già registrate restano consultabili.
create or replace view public.lotti_coda
with (security_invoker = true)
as
select a.id,
       a.soggetto_id,
       s.denominazione as fornitore,
       a.descrizione,
       a.unita_misura,
       case when a.prima_data >= date '2026-01-01' then a.prima_data else periodo.prima_data end as prima_data,
       a.ultima_data,
       case when a.prima_data >= date '2026-01-01' then a.righe else periodo.righe end as righe,
       public.lotti_proposte(a.chiave) as proposte
from public.articoli_fornitore a
join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
join public.soggetti s on s.id = a.soggetto_id
left join lateral (
  select min(f.data) as prima_data, count(*)::integer as righe
  from public.fatture f
  join public.fatture_righe fr on fr.fattura_id = f.id
  where a.prima_data < date '2026-01-01'
    and f.soggetto_id = a.soggetto_id
    and f.verso = 'ricevuta'
    and f.data >= date '2026-01-01'
    and coalesce(fr.prezzo_totale, 0) <> 0
    and public.lotti_chiave(fr.descrizione) = a.chiave
) periodo on true
where a.stato = 'da_associare'
  and a.ultima_data >= date '2026-01-01'
  and (a.prima_data >= date '2026-01-01' or periodo.righe > 0);

create or replace view public.lotti_fornitori_elenco
with (security_invoker = true)
as
select lf.soggetto_id,
       s.denominazione,
       s.partita_iva,
       lf.stato,
       lf.deciso_il,
       count(a.id) as prodotti,
       sum(a.righe) as righe,
       max(a.ultima_data) as ultima_fattura,
       case when lf.stato = 'merce' then count(a.id) filter (
         where a.stato = 'da_associare' and a.ultima_data >= date '2026-01-01'
       ) else 0::bigint end as da_associare,
       case when lf.stato = 'non_merce' then array[]::text[]
            else (array_agg(a.descrizione order by a.righe desc))[1:3] end as esempi
from public.lotti_fornitori lf
join public.soggetti s on s.id = lf.soggetto_id
left join public.articoli_fornitore a on a.soggetto_id = lf.soggetto_id
group by lf.soggetto_id, s.denominazione, s.partita_iva, lf.stato, lf.deciso_il;

create or replace function public.lotti_associa(
  p_articolo uuid,
  p_nome_nostro uuid default null,
  p_nuovo_nome text default null
) returns uuid
language plpgsql security definer set search_path = ''
as $function$
declare v_id uuid;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if not exists (
    select 1 from public.articoli_fornitore a
    join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce'
    where a.id = p_articolo
  ) then
    raise exception 'il fornitore non è di merce: il prodotto non si associa';
  end if;
  if not exists (select 1 from public.articoli_fornitore a where a.id = p_articolo and a.ultima_data >= date '2026-01-01') then
    raise exception 'La coda accetta solo prodotti delle fatture dal 1° gennaio 2026.';
  end if;
  if p_nome_nostro is not null then
    v_id := p_nome_nostro;
  elsif nullif(btrim(p_nuovo_nome), '') is not null then
    select id into v_id from public.nomi_nostri where lower(btrim(nome)) = lower(btrim(p_nuovo_nome));
    if v_id is null then
      insert into public.nomi_nostri(nome, creato_da)
      values (btrim(p_nuovo_nome), auth.jwt()->>'email') returning id into v_id;
    end if;
  else raise exception 'manca il nome nostro';
  end if;
  update public.articoli_fornitore
  set stato = 'associato', nome_nostro_id = v_id, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = p_articolo;
  return v_id;
end
$function$;

create or replace function public.lotti_escludi(p_articolo uuid) returns void
language plpgsql security definer set search_path = ''
as $function$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.articoli_fornitore
  set stato = 'escluso', nome_nostro_id = null, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = p_articolo and ultima_data >= date '2026-01-01';
  if not found then
    raise exception 'La coda accetta solo prodotti delle fatture dal 1° gennaio 2026.';
  end if;
end
$function$;
