-- 0221: strumento permanente per riassociare un pagamento a un altro dipendente.
-- I 4 artefatti «Bonifici…» salvano la scelta del titolare; applicarla è una sola chiamata:
--   select public.applica_riassegnazione(<id partitario>, '<DIPENDENTE IN MAIUSCOLO>' | '__nonstip__' | '__altro__' | '__chiedere__', '<nota>');
-- Ogni applicazione è registrata in riassegnazioni_pagamenti (da chi, a chi, quando). Solo create, insert e update.
create table if not exists public.riassegnazioni_pagamenti (
  id bigserial primary key,
  partitario_id bigint not null references public.partitario_stipendi(id),
  da_dipendente text not null,
  a_dipendente text,
  azione text not null check (azione in ('riassegnato', 'non stipendio', 'altra persona', 'da chiedere')),
  nota text,
  fonte text not null default 'artefatto «Bonifici» del titolare',
  creato_il timestamptz not null default now()
);
alter table public.riassegnazioni_pagamenti enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'riassegnazioni_pagamenti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.riassegnazioni_pagamenti for select using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.applica_riassegnazione(p_id bigint, p_scelta text, p_nota text default null)
returns text
language plpgsql
as $$
declare
  v_old text;
  v_txt text;
begin
  select dipendente into v_old from public.partitario_stipendi where id = p_id and tipo = 'acconto';
  if v_old is null then
    raise exception 'pagamento % non trovato', p_id;
  end if;
  if p_scelta = '__nonstip__' then
    update public.partitario_stipendi
      set escluso = true,
          motivo_esclusione = coalesce(nullif(p_nota, ''), 'non è stipendio (scelta del titolare)'),
          nota = concat_ws(' | ', nullif(nota, ''), '[0221] escluso su scelta del titolare')
      where id = p_id;
    insert into public.riassegnazioni_pagamenti (partitario_id, da_dipendente, a_dipendente, azione, nota) values (p_id, v_old, null, 'non stipendio', p_nota);
    v_txt := 'escluso (non è stipendio)';
  elsif p_scelta = '__altro__' or p_scelta = '__chiedere__' then
    update public.partitario_stipendi
      set nota = concat_ws(' | ', nullif(nota, ''), '[0221] ' || case when p_scelta = '__altro__' then 'da riassociare a un''altra persona' else 'da chiedere' end || coalesce(': ' || nullif(p_nota, ''), ''))
      where id = p_id;
    insert into public.riassegnazioni_pagamenti (partitario_id, da_dipendente, a_dipendente, azione, nota) values (p_id, v_old, null, case when p_scelta = '__altro__' then 'altra persona' else 'da chiedere' end, p_nota);
    v_txt := 'annotato, dipendente invariato';
  else
    if not exists (select 1 from public.partitario_stipendi where dipendente = p_scelta) then
      raise exception 'dipendente % sconosciuto', p_scelta;
    end if;
    if p_scelta = v_old then
      return 'invariato';
    end if;
    update public.partitario_stipendi
      set dipendente = p_scelta,
          nota = concat_ws(' | ', nullif(nota, ''), '[0221] riassociato da ' || v_old || ' a ' || p_scelta || ' su scelta del titolare' || coalesce(': ' || nullif(p_nota, ''), ''))
      where id = p_id;
    update public.pagamenti_riferimenti set dipendente = p_scelta where partitario_id = p_id;
    insert into public.riassegnazioni_pagamenti (partitario_id, da_dipendente, a_dipendente, azione, nota) values (p_id, v_old, p_scelta, 'riassegnato', p_nota);
    v_txt := 'riassociato a ' || p_scelta;
  end if;
  return v_txt;
end;
$$;
