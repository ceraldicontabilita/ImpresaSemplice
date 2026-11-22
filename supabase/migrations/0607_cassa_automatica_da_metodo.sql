-- 0607: fornitori «cassa»: le NUOVE fatture scrivono da sole la riga in Prima nota cassa alla data della fattura
-- (sì del titolare, 22/11/2026). Vale solo per le fatture arrivate dopo l'attivazione (impostazioni.cassa_automatica_dal):
-- le fatture già presenti restano «Cassa: da confermare» e le decide il titolare dai Provvisori.
-- Il metodo è solo quello dell'anagrafica del fornitore (mai l'XML). La riga è «dichiarata», fonte «metodo del fornitore (anagrafica)».
-- Se il titolare annulla la riga, la funzione non la riscrive. Lavoro pianificato `cassa-da-metodo` ogni 10 minuti.
insert into public.impostazioni (chiave, valore) values ('cassa_automatica_dal', to_char(now(), 'YYYY-MM-DD"T"HH24:MI:SSOF'))
  on conflict (chiave) do nothing;

create or replace function public.fatture_cassa_da_metodo()
returns integer language plpgsql security definer set search_path to 'public' as $$
declare v_dal timestamptz; r record; n integer := 0;
begin
  select valore::timestamptz into v_dal from public.impostazioni where chiave = 'cassa_automatica_dal';
  if v_dal is null then return 0; end if;
  for r in
    select c.id, c.data, c.dovuto
      from public.fatture_pagamento_controllo c
      join public.fatture f on f.id = c.id
     where c.stato = 'cassa_da_verificare' and c.metodo = 'cassa'
       and f.creato_il >= v_dal
       and c.data <= (now() at time zone 'Europe/Rome')::date
       and c.dovuto > 0
       and not exists (select 1 from public.prima_nota p where p.fattura_id = c.id and p.fonte = 'metodo del fornitore (anagrafica)')
  loop
    insert into public.prima_nota (registro, data, importo, fattura_id, metodo, esito, nota, fonte, categoria)
    values ('cassa', r.data, -round(r.dovuto, 2), r.id, 'contanti', 'dichiarato',
            'pagata in contanti: il fornitore è «cassa» nell''anagrafica (decisione del titolare 22/11/2026)',
            'metodo del fornitore (anagrafica)', 'Fatture');
    n := n + 1;
  end loop;
  return n;
end $$;

select cron.schedule('cassa-da-metodo', '*/10 * * * *', $$select public.fatture_cassa_da_metodo()$$);
