-- La conta fisica conferma la quantità di un lotto esistente. Solo la differenza entra nei movimenti.
insert into public.albero_tabelle(tabella,ramo,ruolo,nota)
values ('magazzino_conteggi','Magazzino, ricette e laboratorio','dati','Conferme della giacenza fisica per lotto')
on conflict (tabella) do nothing;

insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota)
values ('magazzino_conteggi','riga_id','fatture_righe','id','chiave esterna','Lotto identificato dalla riga di acquisto')
on conflict (da_tabella,da_colonna) do nothing;

create table if not exists public.magazzino_conteggi (
  chiave uuid primary key,
  riga_id bigint not null references public.fatture_righe(id),
  prima numeric not null,
  contata numeric not null check (contata >= 0),
  unita text not null,
  nota text,
  operatore text not null,
  contato_il timestamptz not null default now()
);
create index if not exists magazzino_conteggi_riga_data on public.magazzino_conteggi(riga_id,contato_il desc);

alter table public.magazzino_conteggi enable row level security;
create policy magazzino_conteggi_leggi on public.magazzino_conteggi for select to authenticated using (public.ammesso());
grant select on public.magazzino_conteggi to authenticated;

create or replace function public.magazzino_conta_fisica(
  p_riga bigint,p_attesa numeric,p_contata numeric,p_nota text,p_chiave uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  l record;
  precedente public.magazzino_conteggi;
  differenza numeric;
  nota_pulita text := nullif(left(btrim(coalesce(p_nota,'')),200),'');
  chi text := auth.jwt()->>'email';
begin
  if not public.ammesso() or chi is null then raise exception 'accesso non consentito'; end if;
  if p_riga is null or p_chiave is null or p_attesa is null or p_contata is null
    or p_attesa::text in ('NaN','Infinity','-Infinity') or p_contata::text in ('NaN','Infinity','-Infinity')
    or p_contata<0 or p_contata>=100000000000 or p_contata<>round(p_contata,5) then
    return jsonb_build_object('esito','quantita_non_valida');
  end if;

  lock table public.magazzino_movimenti in share row exclusive mode;
  select * into precedente from public.magazzino_conteggi where chiave=p_chiave;
  if found then
    if precedente.riga_id<>p_riga or precedente.contata<>p_contata or precedente.prima<>p_attesa
      or precedente.operatore<>chi or precedente.nota is distinct from nota_pulita then
      return jsonb_build_object('esito','conteggio_non_valido');
    end if;
    return jsonb_build_object('esito','ok','giacenza',precedente.contata,'differenza',precedente.contata-precedente.prima);
  end if;

  select riga_id,giacenza,unita into l from public.magazzino_lotti where riga_id=p_riga;
  if not found or nullif(btrim(l.unita),'') is null then return jsonb_build_object('esito','lotto_non_disponibile'); end if;
  if l.giacenza<>p_attesa then return jsonb_build_object('esito','giacenza_cambiata','giacenza',l.giacenza); end if;
  if public.unita_famiglia(l.unita)='pezzi' and p_contata<>trunc(p_contata) then
    return jsonb_build_object('esito','pezzi_interi');
  end if;

  differenza := p_contata-l.giacenza;
  if abs(differenza)>=100000000000 or differenza<>round(differenza,3) then
    return jsonb_build_object('esito','rettifica_non_rappresentabile');
  end if;

  insert into public.magazzino_conteggi(chiave,riga_id,prima,contata,unita,nota,operatore)
  values(p_chiave,p_riga,l.giacenza,p_contata,l.unita,nota_pulita,chi);
  if differenza<>0 then
    insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore)
    values(p_riga,case when differenza>0 then 'storno' else 'scarico' end,abs(differenza),l.unita,
      'manuale','Conta fisica' || coalesce(': ' || nota_pulita,''),p_chiave,chi);
  end if;
  return jsonb_build_object('esito','ok','giacenza',p_contata,'differenza',differenza);
end
$$;

-- Uno scarico che ha letto la giacenza prima di una conta non può portare il lotto sotto zero.
create or replace function public.magazzino_conta_controlla_scarico()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare disponibile numeric;
begin
  if not exists (select 1 from public.magazzino_conteggi where riga_id=new.riga_id) then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended('magazzino_riga/' || new.riga_id::text,0));
  select l.giacenza into disponibile from public.magazzino_lotti l where l.riga_id=new.riga_id;
  if found and new.quantita>disponibile then
    raise exception 'Giacenza modificata dalla conta fisica. Ricarica il lotto e riprova.';
  end if;
  return new;
end
$$;

create trigger magazzino_conta_controlla_scarico
before insert on public.magazzino_movimenti
for each row when (new.tipo='scarico') execute function public.magazzino_conta_controlla_scarico();

insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,lavori,tabelle,viste,pagine,associazione)
values ('magazzino_conta_fisica','Magazzino','Giacenza fisica verificata',
  'Conta manuale del lotto da parte dell’operatore', 'Quantità contata nell’unità del lotto e ultimo saldo visualizzato',
  array['magazzino_conta_fisica'],'magazzino_conteggi, magazzino_movimenti','magazzino_lotti, magazzino_saldi_canonici',
  'Magazzino · Conta fisica','Riga di fattura con chiave esterna. Il conteggio resta nello storico e modifica il saldo per differenza, in un’unica operazione.')
on conflict (chiave) do nothing;

CREATE OR REPLACE FUNCTION public.magazzino_tablet_saldo(p_token text, p_nome uuid)
 RETURNS TABLE(unita text, disponibile numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    ),
    saldi as (
      select u.unita, trunc(coalesce((
        select sum(l.giacenza * (m.misura->>'base')::numeric)
        from lotti l
        cross join lateral (select public.lotto_base_documentata(l.descrizione,l.unita,u.famiglia,l.conversione_documentata) as misura) m
        where m.misura->>'famiglia'=u.famiglia
      ),0)/u.fattore,u.decimali) as disponibile,
      (select count(*) from lotti l where public.unita_famiglia(l.unita)=u.famiglia) as lotti_nativi
      from unita_supportate u
    )
    select s.unita,s.disponibile
    from saldi s
    order by (s.disponibile>0) desc,s.lotti_nativi desc,case s.unita when 'kg' then 1 when 'L' then 2 else 3 end;
end
$function$;
