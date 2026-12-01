-- Recupero DatiDDT per gli originali già censiti. Nessun movimento o fattura viene creato.
create or replace function public.ddt_originali_drive_coda(p_dopo uuid, p_limite integer)
returns table(documento_id uuid, drive_id text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  return query
    select f.documento_id, min(pos.drive_id)
    from public.fatture f
    join public.documenti_posizioni pos on pos.documento_id=f.documento_id and pos.drive_id is not null
    where f.verso='ricevuta' and f.data >= date '2026-01-01' and f.ddt_xml is null
      and (p_dopo is null or f.documento_id > p_dopo)
    group by f.documento_id
    order by f.documento_id
    limit least(60,greatest(1,coalesce(p_limite,20)));
end
$$;

create or replace function public.ddt_originale_drive_leggi(p_documento uuid, p_base64 text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  bytes bytea;
  testo text;
  originale xml;
  n integer;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  if p_base64 is null or length(p_base64)>14000000 then return jsonb_build_object('esito','dimensione'); end if;
  bytes := decode(p_base64,'base64');
  if not exists (select 1 from public.documenti where id=p_documento and sha256=encode(sha256(bytes),'hex')) then
    return jsonb_build_object('esito','impronta_diversa');
  end if;
  testo := ltrim(public.testo_da_bytes(bytes), U&'\FEFF' || E' \r\n\t');
  if testo ~* '<!doctype' then return jsonb_build_object('esito','xml_non_ammesso'); end if;
  originale := xmlparse(document testo);
  update public.fatture f set ddt_xml = public.fattura_ddt_da_xml(x.corpo)
  from xmltable(
    ('/' || public.xp('FatturaElettronica/FatturaElettronicaBody')) passing originale
    columns ord for ordinality, corpo xml path '.'
  ) x
  where f.documento_id=p_documento and f.indice_corpo=x.ord and f.verso='ricevuta' and f.ddt_xml is null;
  get diagnostics n = row_count;
  return jsonb_build_object('esito',case when n>0 then 'letto' else 'nessuna_fattura_da_aggiornare' end,'fatture',n);
end
$$;
