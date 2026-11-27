-- Consultazione delle descrizioni commerciali, indipendente dai permessi di scarico.
create or replace function public.lotti_web_cerca_prodotti(p_testo text)
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare
  termini text[] := regexp_split_to_array(lower(trim(p_testo)), '[[:space:]]+');
  risultato jsonb;
begin
  if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
  if p_testo is null or length(trim(p_testo)) not between 2 and 100 then
    raise exception 'Scrivere da 2 a 100 caratteri';
  end if;
  with righe as (
    select r.id, regexp_replace(trim(r.descrizione), '[[:space:]]+', ' ', 'g') as descrizione,
           s.id as soggetto_id, s.denominazione as fornitore, concat(s.paese,s.partita_iva) as iva,
           f.numero, f.data, r.unita_misura, lf.stato, fa.soggetto_id as anagrafica,
           fa.cessato, fa.escluso_magazzino
    from public.fatture_righe r
    join public.fatture f on f.id=r.fattura_id
    join public.soggetti s on s.id=f.soggetto_id
    left join public.lotti_fornitori lf on lf.soggetto_id=s.id
    left join public.fornitori_anagrafica fa on fa.soggetto_id=s.id
    where f.verso='ricevuta' and not coalesce(f.nota_credito,false)
      and coalesce(f.tipo_documento,'') not in ('TD04','TD08') and r.quantita>0
      and trim(r.descrizione)<>''
      and not exists (select 1 from unnest(termini) t
                      where strpos(lower(concat_ws(' ',r.descrizione,s.denominazione,f.numero)),t)=0)
  ), prodotti as (
    select distinct on (soggetto_id,lower(descrizione)) * from righe
    order by soggetto_id,lower(descrizione),data desc,id desc
  ), pagina as (select * from prodotti order by data desc,id desc limit 81)
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',id::text,'description',trim(descrizione),'supplier',fornitore,'vat',iva,
    'number',numero,'date',data,'unit',unita_misura,
    'reason',case when cessato or escluso_magazzino then 'Fornitore escluso dal magazzino'
      when stato='non_merce' then 'Fornitore classificato «non merce» in Lotti'
      when anagrafica is null or stato is distinct from 'merce' then 'Fornitore non abilitato per Lotti'
      else '' end
  ) order by data desc,id desc),'[]'::jsonb) into risultato from pagina;
  return risultato;
end $$;
revoke all on function public.lotti_web_cerca_prodotti(text) from public,anon,authenticated;
grant execute on function public.lotti_web_cerca_prodotti(text) to service_role;
