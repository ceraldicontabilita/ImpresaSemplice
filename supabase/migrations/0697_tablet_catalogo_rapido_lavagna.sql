-- Il tablet cerca per nome prima di calcolare la giacenza di un solo prodotto.
-- Le richieste restano sulla stessa Lavagna e sono separate dallo scarico FIFO.
alter table public.lavagna_magazzino add column if not exists chiave_tablet uuid;
create unique index if not exists lavagna_magazzino_chiave_tablet
  on public.lavagna_magazzino(chiave_tablet);

create or replace function public.magazzino_tablet_prodotti(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  perform public.magazzino_sessione(p_token);
  return (
    select coalesce(jsonb_agg(jsonb_build_object('nome_nostro_id', n.id, 'nome', n.nome) order by n.nome,n.id),'[]'::jsonb)
    from public.nomi_nostri n
  );
end
$$;

create or replace function public.magazzino_tablet_saldo(p_token text,p_nome uuid)
returns table(unita text, disponibile numeric)
language plpgsql
security definer
set search_path = ''
as $$
declare
  nome_prodotto text;
  limite date;
  oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  perform public.magazzino_sessione(p_token);
  select n.nome into nome_prodotto from public.nomi_nostri n where n.id=p_nome;
  if not found then return; end if;
  limite := case when nome_prodotto ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)'
                  then (oggi - interval '1 month')::date else (oggi - interval '3 months')::date end;

  return query
    with lotti as materialized (
      select l.giacenza,l.descrizione,l.unita,l.conversione_documentata
      from public.magazzino_lotti l
      where l.nome_nostro_id=p_nome and l.data_fattura >= limite and l.giacenza>0
    ),
    unita_supportate(unita,famiglia,fattore,decimali) as (
      values ('kg'::text,'massa'::text,1000,3),('L','volume',1000,3),('pz','pezzi',1,0)
    )
    select u.unita, trunc(coalesce((
      select sum(l.giacenza * (m.misura->>'base')::numeric)
      from lotti l
      cross join lateral (select public.lotto_base_documentata(l.descrizione,l.unita,u.famiglia,l.conversione_documentata) as misura) m
      where m.misura->>'famiglia'=u.famiglia
    ),0)/u.fattore,u.decimali)
    from unita_supportate u;
end
$$;

create or replace function public.magazzino_tablet_richiedi(p_token text,p_nome uuid,p_unita text,p_quantita numeric,p_chiave uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  operatore public.dipendenti;
  nome_prodotto text;
  voce bigint;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  operatore := public.magazzino_sessione(p_token);
  if p_nome is null or p_chiave is null or p_unita is null or p_unita not in ('kg','L','pz')
    or p_quantita is null or p_quantita::text in ('NaN','Infinity','-Infinity')
    or p_quantita <= 0 or p_quantita <> trunc(p_quantita,case when p_unita='pz' then 0 else 3 end) then
    return jsonb_build_object('esito','quantita_non_valida');
  end if;
  select n.nome into nome_prodotto from public.nomi_nostri n where n.id=p_nome;
  if not found then return jsonb_build_object('esito','prodotto_non_valido'); end if;

  insert into public.lavagna_magazzino(nome_nostro_id,testo,quantita,unita,creato_da,chiave_tablet)
  values(p_nome,nome_prodotto,p_quantita,p_unita,operatore.nominativo,p_chiave)
  on conflict (chiave_tablet) do nothing returning id into voce;
  if voce is null then
    select l.id into voce from public.lavagna_magazzino l
    where l.chiave_tablet=p_chiave and l.nome_nostro_id=p_nome and l.unita=p_unita
      and l.quantita=p_quantita and l.creato_da=operatore.nominativo;
  end if;
  if voce is null then return jsonb_build_object('esito','richiesta_non_valida'); end if;
  return jsonb_build_object('esito','aggiunto_lavagna','id',voce,'nome',operatore.nominativo);
end
$$;

update public.fonti_dati
set dato='Prelievi e richieste al banco per prodotto canonico',
    si_legge_da='Nomi canonici per la ricerca; giacenza utilizzabile calcolata per il prodotto scelto',
    tabelle='magazzino_movimenti, lavagna_magazzino, dipendenti',
    associazione='PIN personale; prodotto per ID canonico; richiesta sulla Lavagna; solo Preleva scarica con FIFO'
where chiave='prelievo_tablet_banco';
