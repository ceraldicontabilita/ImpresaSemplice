-- 0578: partitario dei dipendenti: «natura» di ogni bonifico (acconto, saldo, stipendio, TFR, tredicesima…) e bonifici a persone da associare
-- (risposta del titolare, 21/11/2026, sull'acconto al dipendente: «viene sempre dai bonifici: come associ una fattura a un bonifico, devi associare un bonifico a un dipendente;
-- adesso è acconto, saldo, TFR… mettilo nel partitario di quel dipendente»).
-- Come si decide la natura (mai dal nome, mai da una regola sul nome della persona):
--   1) la dichiara il titolare (natura_fonte «dichiarata dal titolare»);
--   2) si legge dalla causale scritta nel documento (ricevuta del bonifico o estratto: pagamenti_riferimenti.causale): TFR / liquidazione, acconto o anticipo, tredicesima, stipendio;
--   3) si ricava dall'abbinamento al cedolino: bonifico unico che paga il cedolino = stipendio; l'ultimo di più bonifici che chiudono il cedolino = saldo; gli altri = acconto;
--   4) altrimenti «da confermare» (non si inventa).
alter table public.partitario_stipendi add column if not exists natura text, add column if not exists natura_fonte text;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'partitario_stipendi_natura_check') then
    alter table public.partitario_stipendi add constraint partitario_stipendi_natura_check
      check (natura is null or natura in ('stipendio', 'acconto', 'saldo', 'TFR', 'tredicesima', 'rimborso', 'altro'));
  end if;
end $$;

create or replace view public.partitario_pagamenti_natura with (security_invoker = true) as
with pp as (
  select p.id, p.natura as natura_manuale, r.causale
  from public.partitario_stipendi p left join public.pagamenti_riferimenti r on r.partitario_id = p.id
  where p.tipo = 'acconto'
),
ab as (
  select x.pagamento_id, x.cedolino_id,
         row_number() over (partition by x.pagamento_id order by x.importo desc, x.cedolino_id) as rn_pag,
         row_number() over (partition by x.cedolino_id order by pc.data desc, x.pagamento_id desc) as rn_ced
  from public.cedolini_abbinamenti x join public.partitario_stipendi pc on pc.id = x.pagamento_id
  where x.valido
),
n as (
  select pp.id, pp.natura_manuale, pp.causale,
    (pp.causale ~* '(^|[^a-z])t\.?f\.?r\.?([^a-z]|$)|fine rapporto|liquidazione|acconto|anticipo|(^|[^a-z])acc\.?([^a-z]|$)|tredicesima|13ma|13\.a|stipend|retribuz') as da_causale,
    case
      when pp.causale ~* '(^|[^a-z])t\.?f\.?r\.?([^a-z]|$)|fine rapporto|liquidazione' then 'TFR'
      when pp.causale ~* 'acconto|anticipo|(^|[^a-z])acc\.?([^a-z]|$)' then 'acconto'
      when pp.causale ~* 'tredicesima|13ma|13\.a' then 'tredicesima'
      when pp.causale ~* 'stipend|retribuz' then 'stipendio'
      when ab.cedolino_id is not null and cs.stato = 'pagato' and cs.n_pagamenti = 1 then 'stipendio'
      when ab.cedolino_id is not null and cs.n_pagamenti > 1 and ab.rn_ced = 1 and cs.residuo <= 0.5 then 'saldo'
      when ab.cedolino_id is not null then 'acconto'
    end as natura_derivata
  from pp
  left join ab on ab.pagamento_id = pp.id and ab.rn_pag = 1
  left join public.cedolini_pagamento_stato cs on cs.cedolino_id = ab.cedolino_id
)
select n.id as partitario_id,
       coalesce(n.natura_manuale, n.natura_derivata, 'da confermare') as natura,
       case when n.natura_manuale is not null then 'dichiarata dal titolare'
            when n.natura_derivata is null then null
            when n.da_causale then 'causale del documento'
            else 'abbinamento al cedolino' end as fonte
from n;
alter view public.partitario_pagamenti_natura set (security_invoker = true);
grant select on public.partitario_pagamenti_natura to authenticated;

-- Bonifici in uscita del 2026 che nominano una persona dell'anagrafica ma non sono nel partitario, né collegati a una fattura o alla prima nota.
-- Le commissioni «ADD.SPE» (0,75-1,10 € per bonifico) non sono pagamenti alla persona: sono spese della banca.
create or replace view public.bonifici_dipendenti_da_associare with (security_invoker = true) as
with cand as (
  select m.id as movimento_id, m.data_contabile as data, -m.importo as importo, left(m.descrizione, 140) as descrizione,
    (select d.nominativo from public.dipendenti d
      where length(split_part(d.nominativo, ' ', 1)) > 3 and m.descrizione ilike '%' || split_part(d.nominativo, ' ', 1) || '%'
      order by (m.descrizione ilike '%' || split_part(d.nominativo, ' ', 2) || '%') desc, d.attivo desc limit 1) as candidato,
    (select count(*) from public.dipendenti d
      where length(split_part(d.nominativo, ' ', 1)) > 3 and m.descrizione ilike '%' || split_part(d.nominativo, ' ', 1) || '%') as n_candidati
  from public.movimenti_banca m
  where m.importo < 0 and m.data_contabile >= date '2026-01-01'
    and m.descrizione ~* 'bonifico|bon\.|disposizione|vs\.disp' and m.descrizione !~* 'add\.?\s?spe'
    and not exists (select 1 from public.partitario_stipendi p where p.movimento_id = m.id)
    and not exists (select 1 from public.banca_collegamenti b where b.movimento_id = m.id and b.annullato_il is null)
    and not exists (select 1 from public.prima_nota pn where pn.movimento_id = m.id and pn.annullato_il is null)
)
select * from cand where candidato is not null;
alter view public.bonifici_dipendenti_da_associare set (security_invoker = true);
grant select on public.bonifici_dipendenti_da_associare to authenticated;

-- Associa un bonifico a una persona (come si associa una bonifico a una fattura): crea il pagamento nel partitario, con la natura se il titolare la dichiara.
create or replace function public.partitario_associa_bonifico(p_movimento bigint, p_dipendente text, p_natura text default null) returns bigint
language plpgsql security definer set search_path to 'public' as $$
declare m public.movimenti_banca%rowtype; v_nom text; v_id bigint; v_nat text := nullif(btrim(coalesce(p_natura, '')), '');
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select * into m from public.movimenti_banca where id = p_movimento;
  if not found or m.importo >= 0 then raise exception 'il movimento non è un pagamento in uscita'; end if;
  if exists (select 1 from public.partitario_stipendi where movimento_id = p_movimento) then raise exception 'questo bonifico è già nel partitario'; end if;
  select nominativo into v_nom from public.dipendenti where upper(nominativo) = upper(btrim(p_dipendente)) limit 1;
  if v_nom is null then raise exception 'persona non trovata in anagrafica'; end if;
  if v_nat is not null and v_nat not in ('stipendio', 'acconto', 'saldo', 'TFR', 'tredicesima', 'rimborso', 'altro') then raise exception 'natura non valida'; end if;
  insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota, natura, natura_fonte)
  values (upper(v_nom), m.data_contabile, 'acconto', 'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'), -m.importo, p_movimento,
          'associato dal titolare dal movimento di banca (' || left(m.descrizione, 80) || ')', v_nat, case when v_nat is not null then 'dichiarata dal titolare' end)
  returning id into v_id;
  return v_id;
end $$;
grant execute on function public.partitario_associa_bonifico(bigint, text, text) to authenticated;

-- Il titolare dichiara (o cambia) la natura di un pagamento già nel partitario; null = torna alla lettura dai documenti.
create or replace function public.partitario_natura_imposta(p_id bigint, p_natura text) returns text
language plpgsql security definer set search_path to 'public' as $$
declare v_nat text := nullif(btrim(coalesce(p_natura, '')), '');
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if v_nat is not null and v_nat not in ('stipendio', 'acconto', 'saldo', 'TFR', 'tredicesima', 'rimborso', 'altro') then raise exception 'natura non valida'; end if;
  update public.partitario_stipendi set natura = v_nat, natura_fonte = case when v_nat is not null then 'dichiarata dal titolare' end where id = p_id and tipo = 'acconto';
  if not found then return 'non_trovato'; end if;
  return 'ok';
end $$;
grant execute on function public.partitario_natura_imposta(bigint, text) to authenticated;

-- Domanda per il titolare (il bonifico non ha causale).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-22', 'Bonifico di 5.800 € del 16/11/2026 a Ceraldi Vincenzo: che cos''è?',
       'Nella banca c''è un bonifico in uscita di 5.800,00 € del 16/11/2026 «a favore di Ceraldi Vincenzo» senza causale (notprovide). Nell''anagrafica ci sono tre persone con il cognome Ceraldi. È un acconto o uno stipendio, un rimborso, oppure un movimento da socio? Dimmi la persona e la natura: lo associo nella pagina «Fascicolo paghe » › «Da chiarire» (bonifici da associare).'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Bonifico di 5.800 € del 16/11/2026%');
