insert into public.albero_tabelle(tabella,ramo,ruolo,nota) values
  ('paypal_api_osservazioni','Banca e pagamenti','dati','Eventi Reporting PayPal, anche precedenti alla contabilizzazione')
  on conflict (tabella) do nothing;
insert into public.albero_relazioni(da_tabella,da_colonna,protezione,nota) values
  ('paypal_api_osservazioni','transaction_id','id esterno: non è un legame','ID restituito da PayPal anche per eventi senza movimento contabilizzato')
  on conflict do nothing;
-- Reporting PayPal può restituire più eventi per lo stesso ID. Le osservazioni
-- della ricerca completa non costituiscono da sole movimenti di saldo.
create table public.paypal_api_osservazioni (
  transaction_id text not null,
  codice_evento text not null,
  valuta text not null,
  stato text,
  aggiornato_api timestamptz not null,
  data date not null,
  lordo numeric,
  tariffa numeric,
  netto numeric,
  tipo text,
  controparte text,
  email text,
  dati_api jsonb not null,
  incide_saldo boolean,
  visto_il timestamptz not null default now(),
  primary key (transaction_id, codice_evento, valuta)
);
alter table public.paypal_api_osservazioni enable row level security;
create policy lettura_ammessi on public.paypal_api_osservazioni
  for select to authenticated using ((select public.ammesso()));
-- Tutte le scritture passano dal ruolo del lettore sul server.
revoke all on public.paypal_api_osservazioni from public, anon, authenticated;
grant select on public.paypal_api_osservazioni to authenticated;
grant all on public.paypal_api_osservazioni to service_role;

create function public.paypal_api_acquisisci(p_righe jsonb, p_solo_osservazioni boolean default false)
returns integer language plpgsql security invoker set search_path = '' as $$
declare
  r record;
  attuale public.paypal_api_osservazioni%rowtype;
  n integer := 0;
begin
  -- Ordine comune agli import concorrenti. Un evento già aggiornato non torna indietro.
  for r in select * from jsonb_to_recordset(p_righe) as x(
    transaction_id text, codice_evento text, valuta text, stato text, aggiornato_api timestamptz,
    data date, lordo numeric, tariffa numeric, tipo text, controparte text, email text,
    dati_api jsonb, incide_saldo boolean)
    order by transaction_id,codice_evento,valuta,aggiornato_api
  loop
    insert into public.paypal_api_osservazioni as a
      (transaction_id,codice_evento,valuta,stato,aggiornato_api,data,lordo,tariffa,netto,tipo,controparte,email,dati_api,incide_saldo)
    values (r.transaction_id,r.codice_evento,r.valuta,r.stato,r.aggiornato_api,r.data,r.lordo,r.tariffa,
      r.lordo+coalesce(r.tariffa,0),r.tipo,r.controparte,r.email,r.dati_api,r.incide_saldo)
    on conflict (transaction_id,codice_evento,valuta) do update set
      stato=excluded.stato, aggiornato_api=excluded.aggiornato_api, data=excluded.data, lordo=excluded.lordo,
      tariffa=excluded.tariffa,netto=excluded.netto,
      tipo=coalesce(excluded.tipo,a.tipo),controparte=coalesce(excluded.controparte,a.controparte),
      email=coalesce(excluded.email,a.email),
      dati_api=case when p_solo_osservazioni and a.aggiornato_api=excluded.aggiornato_api and a.stato is not distinct from excluded.stato then a.dati_api else excluded.dati_api end,
      incide_saldo=coalesce(excluded.incide_saldo,a.incide_saldo),visto_il=now()
    where excluded.aggiornato_api > a.aggiornato_api
      or (excluded.aggiornato_api = a.aggiornato_api and (
          a.stato is not distinct from excluded.stato or a.stato is null or a.stato='P'
          or (a.stato='S' and excluded.stato='V')))
    returning * into attuale;
    if not found then continue; end if;
    n := n+1;
    if p_solo_osservazioni then continue; end if;
    if attuale.stato='S' and attuale.incide_saldo and attuale.netto is not null and attuale.valuta<>'' then
      insert into public.paypal_movimenti
        (transaction_id,data,tipo,controparte,email,valuta,lordo,tariffa,netto,fonte,dati_api)
      values (attuale.transaction_id,attuale.data,attuale.tipo,attuale.controparte,attuale.email,
        attuale.valuta,attuale.lordo,attuale.tariffa,attuale.netto,'api',attuale.dati_api)
      on conflict (transaction_id) do nothing;
    end if;
    -- Su un movimento esistente si arricchisce il solo JSON API. PDF, importi,
    -- finanziamento, banca e collegamenti manuali restano di competenza delle loro fonti.
    update public.paypal_movimenti p set dati_api=attuale.dati_api
    where p.transaction_id=attuale.transaction_id and p.valuta=attuale.valuta and p.lordo=attuale.lordo
      and (attuale.incide_saldo or p.dati_api #>> '{transaction_info,transaction_event_code}'=attuale.codice_evento)
      and (p.dati_api is null or p.dati_api #>> '{transaction_info,transaction_event_code}'=attuale.codice_evento)
      and coalesce(nullif(p.dati_api #>> '{transaction_info,transaction_updated_date}','')::timestamptz,
                   '-infinity'::timestamptz) <= attuale.aggiornato_api
      and p.dati_api is distinct from attuale.dati_api;
  end loop;
  return n;
end $$;
revoke all on function public.paypal_api_acquisisci(jsonb,boolean) from public,anon,authenticated;
grant execute on function public.paypal_api_acquisisci(jsonb,boolean) to service_role;
