create function public.controllo_giornaliero_avanzamento()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.ammesso() is not true then raise exception 'Accesso negato'; end if;

  return (
    with originali as (
      select coalesce(nullif(d.tipo, ''), 'non classificato') as tipo,
             count(*) as totale,
             count(*) filter (where q.stato = 'verificato' and s.id is not null) as verificati
      from public.documenti d
      left join public.documenti_originali_storage q on q.documento_id = d.id
      left join storage.objects s on s.bucket_id = 'archivio-originali' and s.name = q.percorso
      where q.documento_id is not null or exists (
        select 1 from public.documenti_posizioni p
        where p.documento_id = d.id and nullif(btrim(p.drive_id), '') is not null
      )
      group by 1
    ),
    menu as (
      select count(*) as totale,
             count(*) filter (where allergeni_confermati and allergeni is not null) as confermati
      from public.prodotti
      where visibilita <> 'nascosto'
    ),
    rate as (
      select count(*) as totale,
             count(*) filter (where stato = 'pagata' and (
               movimento_id is not null or ricevuta_documento_id is not null
               or f24_id is not null or riscontro_contabile_documento_id is not null
             )) as riscontrate
      from public.riscossione_rate
      where scadenza <= (now() at time zone 'Europe/Rome')::date
    )
    select jsonb_build_object(
      'storage', (select jsonb_build_object(
        'fatti', coalesce(sum(verificati), 0), 'totale', coalesce(sum(totale), 0),
        'flussi', coalesce(jsonb_agg(to_jsonb(originali) order by tipo), '[]'::jsonb)
      ) from originali),
      'menu', (select jsonb_build_object('fatti', confermati, 'totale', totale) from menu),
      'rate', (select jsonb_build_object('fatti', riscontrate, 'totale', totale) from rate)
    )
  );
end
$$;

revoke all on function public.controllo_giornaliero_avanzamento() from public, anon, authenticated;
grant execute on function public.controllo_giornaliero_avanzamento() to authenticated;
