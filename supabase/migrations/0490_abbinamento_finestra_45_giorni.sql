-- 0490: il terzo passo dell'abbinamento (finestra) guarda anche i bonifici fino a 45 giorni PRIMA della fine del mese del cedolino (prima 20): le liquidazioni vengono pagate prima
-- (esempio: Moscato, bonifico di 15.000 € del 07/08/2026 per il cedolino di agosto 2026 di 12.721,62 €). I passi «esatto» e «somma» restano come prima. Nessun drop, nessuna cancellazione.
create or replace function public.abbina_cedolini_pagamenti()
returns jsonb
language plpgsql
security definer
set search_path = public
as $f$
declare
  g bigint;
  c record;
  a record;
  pid bigint;
  p1 bigint;
  p2 bigint;
  rem_c numeric;
  rem_p numeric;
  take numeric;
  n_esatto int := 0;
  n_somma int := 0;
  n_fin int := 0;
begin
  if not (coalesce(auth.role(), '') = 'service_role' or (select public.ammesso())) then
    raise exception 'non ammesso';
  end if;
  g := (extract(epoch from clock_timestamp()) * 1000)::bigint;
  update public.cedolini_abbinamenti set valido = false where valido;

  -- 1) esatto
  for c in select p.id, p.dipendente, p.data, coalesce(p.importo_firmato, p.importo) as imp
             from public.partitario_stipendi p
            where p.tipo = 'cedolino' and not p.escluso and coalesce(p.importo_firmato, p.importo) > 0
            order by p.dipendente, p.data, p.id
  loop
    pid := null;
    select a2.id into pid from public.partitario_stipendi a2
     where a2.dipendente = c.dipendente and a2.tipo = 'acconto' and not a2.escluso and a2.importo = c.imp
       and a2.data between c.data - 20 and c.data + 75
       and not exists (select 1 from public.cedolini_abbinamenti x where x.giro = g and x.pagamento_id = a2.id)
     order by abs(a2.data - (c.data + 6)), a2.id limit 1;
    if pid is not null then
      insert into public.cedolini_abbinamenti (giro, cedolino_id, pagamento_id, importo, metodo) values (g, c.id, pid, c.imp, 'esatto');
      n_esatto := n_esatto + 1;
    end if;
  end loop;

  -- 2) somma di due bonifici
  for c in select p.id, p.dipendente, p.data, coalesce(p.importo_firmato, p.importo) as imp
             from public.partitario_stipendi p
            where p.tipo = 'cedolino' and not p.escluso and coalesce(p.importo_firmato, p.importo) > 0
              and not exists (select 1 from public.cedolini_abbinamenti x where x.giro = g and x.cedolino_id = p.id)
            order by p.dipendente, p.data, p.id
  loop
    p1 := null; p2 := null;
    select b1.id, b2.id into p1, p2
      from public.partitario_stipendi b1
      join public.partitario_stipendi b2 on b2.dipendente = b1.dipendente and b2.id > b1.id
     where b1.dipendente = c.dipendente and b1.tipo = 'acconto' and b2.tipo = 'acconto' and not b1.escluso and not b2.escluso
       and b1.importo + b2.importo = c.imp
       and b1.data between c.data - 20 and c.data + 75 and b2.data between c.data - 20 and c.data + 75
       and not exists (select 1 from public.cedolini_abbinamenti x where x.giro = g and x.pagamento_id in (b1.id, b2.id))
     order by abs(b1.data - (c.data + 6)) + abs(b2.data - (c.data + 6)), b1.id limit 1;
    if p1 is not null then
      insert into public.cedolini_abbinamenti (giro, cedolino_id, pagamento_id, importo, metodo)
        select g, c.id, z.id, z.importo, 'somma' from public.partitario_stipendi z where z.id in (p1, p2);
      n_somma := n_somma + 1;
    end if;
  end loop;

  -- 3) finestra: i bonifici restanti coprono i cedolini restanti, in ordine di data
  for c in select p.id, p.dipendente, p.data, coalesce(p.importo_firmato, p.importo) as imp
             from public.partitario_stipendi p
            where p.tipo = 'cedolino' and not p.escluso and coalesce(p.importo_firmato, p.importo) > 0
            order by p.dipendente, p.data, p.id
  loop
    rem_c := c.imp - coalesce((select sum(x.importo) from public.cedolini_abbinamenti x where x.giro = g and x.cedolino_id = c.id), 0);
    continue when rem_c <= 0;
    for a in select a2.id, a2.importo
               from public.partitario_stipendi a2
              where a2.dipendente = c.dipendente and a2.tipo = 'acconto' and not a2.escluso
                and a2.data between c.data - 45 and c.data + 120
              order by a2.data, a2.id
    loop
      exit when rem_c <= 0;
      rem_p := a.importo - coalesce((select sum(x.importo) from public.cedolini_abbinamenti x where x.giro = g and x.pagamento_id = a.id), 0);
      continue when rem_p <= 0;
      take := least(rem_c, rem_p);
      insert into public.cedolini_abbinamenti (giro, cedolino_id, pagamento_id, importo, metodo) values (g, c.id, a.id, take, 'finestra');
      rem_c := rem_c - take;
      n_fin := n_fin + 1;
    end loop;
  end loop;

  return jsonb_build_object('giro', g, 'esatti', n_esatto, 'somme', n_somma, 'finestra', n_fin);
end
$f$;

