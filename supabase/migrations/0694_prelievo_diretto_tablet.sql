-- Prelievo al banco. Il PIN e il motore FIFO sono quelli della Lavagna.
create or replace function public.magazzino_tablet_catalogo(p_token text)
returns table(nome_nostro_id uuid, nome text, unita text, disponibile numeric)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  perform public.magazzino_sessione(p_token);

  return query
    with saldi as materialized (
      select s.nome_nostro_id, s.nome_nostro, s.unita_saldo,
             public.unita_famiglia(s.unita_saldo) as famiglia,
             public.unita_fattore(s.unita_saldo) as fattore,
             case when s.nome_nostro ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)'
                  then ((now() at time zone 'Europe/Rome')::date - interval '1 month')::date
                  else ((now() at time zone 'Europe/Rome')::date - interval '3 months')::date end as limite
      from public.magazzino_saldi_canonici s
      where s.formato = '' and s.giacenza > 0 and s.unita_saldo in ('kg','L','pz')
    ),
    utilizzabili as (
      select s.nome_nostro_id, s.nome_nostro, s.unita_saldo,
             trunc(sum(l.giacenza * (m.misura->>'base')::numeric) / s.fattore,
                   case when s.unita_saldo = 'pz' then 0 else 3 end) as qta
      from saldi s
      join public.magazzino_lotti l on l.nome_nostro_id = s.nome_nostro_id
        and l.data_fattura >= s.limite and l.giacenza > 0
      cross join lateral (select public.lotto_base_documentata(l.descrizione, l.unita, s.famiglia,
                                                                l.conversione_documentata) as misura) m
      where m.misura->>'famiglia' = s.famiglia
      group by s.nome_nostro_id, s.nome_nostro, s.unita_saldo, s.fattore
    )
    select u.nome_nostro_id, u.nome_nostro, u.unita_saldo, u.qta
    from utilizzabili u
    where u.qta > 0
    order by u.nome_nostro, u.unita_saldo, u.nome_nostro_id;
end
$$;

create or replace function public.magazzino_tablet_preleva(
  p_token text, p_nome uuid, p_unita text, p_quantita numeric, p_chiave uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  operatore public.dipendenti;
  esito jsonb;
  fattore numeric;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
  operatore := public.magazzino_sessione(p_token);
  if p_nome is null or p_chiave is null or p_unita is null or p_unita not in ('kg','L','pz')
    or p_quantita is null or p_quantita::text in ('NaN','Infinity','-Infinity')
    or p_quantita <= 0 or p_quantita <> trunc(p_quantita, case when p_unita = 'pz' then 0 else 3 end) then
    return jsonb_build_object('esito','quantita_non_valida');
  end if;
  fattore := public.unita_fattore(p_unita);
  lock table public.magazzino_movimenti in share row exclusive mode;
  esito := public.magazzino_scarica_interna(
    p_nome, p_quantita * fattore, public.unita_famiglia(p_unita),
    'Prelievo al banco · tablet', p_chiave, operatore.nominativo
  );
  if esito->>'esito' = 'giacenza_insufficiente' then
    return esito || jsonb_build_object('disponibile', trunc((esito->>'disponibile')::numeric / fattore, case when p_unita = 'pz' then 0 else 3 end));
  end if;
  return esito || jsonb_build_object('nome', operatore.nominativo);
end
$$;

insert into public.fonti_dati(chiave, gruppo, dato, arriva_da, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('prelievo_tablet_banco','Magazzino','Prelievi al banco per prodotto canonico',
  'Operatore con PIN personale della scheda dipendente',
  'Catalogo di giacenze utilizzabili; prodotto, unità e quantità scelti dal tablet',
  array['magazzino-tablet'],'magazzino_movimenti, dipendenti','magazzino_saldi_canonici, magazzino_lotti',
  'Magazzino · Preleva dal magazzino · Tablet',
  'Operatore dalla sessione PIN; prodotto per ID canonico; lo scarico usa il FIFO esistente')
on conflict (chiave) do nothing;
