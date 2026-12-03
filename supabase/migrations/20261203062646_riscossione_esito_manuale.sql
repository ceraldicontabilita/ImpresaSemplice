alter table public.riscossione_rate
  add column dichiarazioni_pagamento jsonb not null default '[]'::jsonb
  check (jsonb_typeof(dichiarazioni_pagamento) = 'array');

comment on column public.riscossione_rate.dichiarazioni_pagamento is
  'Storico delle dichiarazioni manuali di stato, distinto dai riscontri di pagamento.';

create or replace view public.riscossione_rate_stato with (security_invoker = true) as
select r.protocollo, r.n, r.scadenza, r.quota_capitale, r.quota_mora, r.quota_interessi,
       r.quota_compensi, r.spese, r.importo, r.stato, r.pagata_il, r.importo_pagato,
       r.via, r.movimento_id, r.f24_id, r.ricevuta_documento_id, r.nota, r.collegata_il,
       r.stato = 'da_associare' and r.scadenza < current_date as scaduta_senza_pagamento,
       r.dichiarazioni_pagamento -> -1 ->> 'esito' as esito_manuale,
       jsonb_array_length(r.dichiarazioni_pagamento) as revisione_manuale
from public.riscossione_rate r;

create function public.riscossione_dichiara_rata(
  p_protocollo text, p_n integer, p_esito text, p_revisione integer
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_autore uuid := auth.uid();
  v_stato text;
  v_storico jsonb;
begin
  if v_autore is null or public.ammesso() is not true then
    raise exception 'Accesso non consentito';
  end if;
  if p_esito is null or p_esito not in ('pagata', 'da_pagare', 'da_verificare')
     or p_revisione is null or p_revisione < 0 then
    raise exception 'Scelta della rata non valida';
  end if;

  select r.stato, r.dichiarazioni_pagamento into v_stato, v_storico
  from public.riscossione_rate r
  where r.protocollo = p_protocollo and r.n = p_n
  for update;
  if not found then
    raise exception 'Rata non trovata';
  end if;
  if v_stato = 'pagata' then
    raise exception 'Il pagamento risulta già registrato. Ricarica il fascicolo.';
  end if;
  if coalesce(v_storico -> -1 ->> 'esito', 'da_verificare') = p_esito then
    return;
  end if;
  if jsonb_array_length(v_storico) <> p_revisione then
    raise exception 'La scelta è cambiata. Ricarica il fascicolo e verifica il nuovo stato.' using errcode = '40001';
  end if;

  update public.riscossione_rate
  set dichiarazioni_pagamento = v_storico || jsonb_build_array(jsonb_build_object(
    'esito', p_esito, 'autore', v_autore, 'registrato_il', clock_timestamp()
  ))
  where protocollo = p_protocollo and n = p_n;
end;
$$;

revoke all on function public.riscossione_dichiara_rata(text, integer, text, integer) from public, anon, authenticated;
grant execute on function public.riscossione_dichiara_rata(text, integer, text, integer) to authenticated;

notify pgrst, 'reload schema';
