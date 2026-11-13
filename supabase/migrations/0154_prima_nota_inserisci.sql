alter table public.prima_nota add column if not exists categoria text;

create or replace function public.prima_nota_inserisci(p_registro text, p_data date, p_verso text, p_importo numeric, p_metodo text, p_categoria text, p_descrizione text)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id bigint;
  v_importo numeric;
begin
  if p_registro is null or p_registro not in ('cassa','banca','sumup','carta') then
    raise exception 'Registro non valido';
  end if;
  if p_verso is null or p_verso not in ('entrata','uscita') then
    raise exception 'Scegli entrata o uscita';
  end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > current_date then
    raise exception 'La data deve essere dal 01/01/2026 a oggi';
  end if;
  if p_importo is null or p_importo <= 0 or p_importo > 1000000 then
    raise exception 'Importo non valido';
  end if;
  if p_metodo is not null and p_metodo not in ('assegno','bonifico','carta','contanti','sdd') then
    raise exception 'Metodo non valido';
  end if;
  if coalesce(trim(p_categoria), '') = '' then
    raise exception 'Categoria obbligatoria';
  end if;
  if coalesce(trim(p_descrizione), '') = '' then
    raise exception 'Descrizione obbligatoria';
  end if;
  v_importo := case when p_verso = 'uscita' then -round(p_importo, 2) else round(p_importo, 2) end;
  insert into public.prima_nota (registro, data, importo, metodo, esito, nota, fonte, categoria)
  values (p_registro, p_data, v_importo, p_metodo, 'dichiarato', trim(p_descrizione), 'inserimento manuale del titolare', trim(p_categoria))
  returning id into v_id;
  return v_id;
end $$;

revoke all on function public.prima_nota_inserisci(text, date, text, numeric, text, text, text) from public;
grant execute on function public.prima_nota_inserisci(text, date, text, numeric, text, text, text) to authenticated, service_role;
