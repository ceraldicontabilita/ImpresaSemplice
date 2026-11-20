-- 0515: pagamenti fatti con carte personali e rimborso dalla Prima nota cassa (richiesta del titolare 20/11/2026: «la società deve rimborsare a Valerio»).
-- Caso: Cromo ET2070 (424,56 €, 20/03/2026), pagata per errore con la carta di credito personale di Valerio (app Fatture Ceraldi).
-- 1) pagamenti_carte_personali: chi ha pagato con la propria carta, quale fattura, quanto. La fattura risulta pagata (stato «pagata_carta_personale»), ma la società ha un debito verso chi ha anticipato.
-- 2) rimborsi_carte_personali: il rimborso è un'uscita della Prima nota cassa (categoria «rimborso carte personali», dal contante prelevato) agganciata ai pagamenti.
-- 3) Automatismo: carte_personali_abbina_rimborsi() (lavoro «carte-personali-rimborsi», ogni 15 minuti) aggancia ogni uscita di cassa «rimborso carte personali» ai pagamenti da rimborsare
--    (prima quello dello stesso importo, poi i più vecchi); non inventa: se non si capisce a chi è il rimborso, non aggancia.
-- 4) Funzioni per la pagina «Carte personali»: carta_personale_registra(), rimborso_carte_personali_registra().
-- Nessun drop, nessuna cancellazione.

create table if not exists public.pagamenti_carte_personali (
  id bigserial primary key,
  intestatario text not null check (btrim(intestatario) <> ''),
  fattura_id uuid references public.fatture(id) on delete restrict,
  data date not null,
  importo numeric(12,2) not null check (importo > 0),
  descrizione text not null check (btrim(descrizione) <> ''),
  fonte text,
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);
create table if not exists public.rimborsi_carte_personali (
  id bigserial primary key,
  pagamento_id bigint not null references public.pagamenti_carte_personali(id) on delete restrict,
  prima_nota_id bigint not null references public.prima_nota(id) on delete restrict,
  importo numeric(12,2) not null check (importo > 0),
  esito text not null check (esito in ('automatico', 'titolare')),
  motivo text,
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);
create unique index if not exists rimborsi_carte_personali_unico on public.rimborsi_carte_personali (pagamento_id, prima_nota_id) where annullato_il is null;
alter table public.pagamenti_carte_personali enable row level security;
alter table public.rimborsi_carte_personali enable row level security;
do $mig$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'pagamenti_carte_personali' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.pagamenti_carte_personali for select using ((select public.ammesso()));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'rimborsi_carte_personali' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.rimborsi_carte_personali for select using ((select public.ammesso()));
  end if;
end $mig$;

-- Elenco dei pagamenti con quanto è già stato rimborsato.
create or replace view public.carte_personali_elenco with (security_invoker = true) as
select p.id, p.intestatario, p.data, p.importo, p.descrizione, p.fattura_id, f.numero as fattura_numero, s.denominazione as fornitore,
  coalesce(r.rimborsato, 0)::numeric(12,2) as rimborsato,
  (p.importo - coalesce(r.rimborsato, 0))::numeric(12,2) as da_rimborsare,
  case when coalesce(r.rimborsato, 0) >= p.importo - 0.005 then 'rimborsato'
       when coalesce(r.rimborsato, 0) > 0 then 'rimborsato_in_parte'
       else 'da_rimborsare' end as stato,
  r.rimborsi, p.fonte
from public.pagamenti_carte_personali p
left join public.fatture f on f.id = p.fattura_id
left join public.soggetti s on s.id = f.soggetto_id
left join lateral (
  select sum(x.importo) as rimborsato,
         string_agg(to_char(pn.data, 'DD/MM/YYYY') || ' ' || x.importo || ' €', '; ' order by pn.data) as rimborsi
  from public.rimborsi_carte_personali x join public.prima_nota pn on pn.id = x.prima_nota_id
  where x.pagamento_id = p.id and x.annullato_il is null
) r on true
where p.annullato_il is null;

-- Uscite della Prima nota cassa che sono rimborsi di carte personali (categoria, oppure nota che lo dice).
create or replace view public.carte_personali_rimborsi_cassa with (security_invoker = true) as
select pn.id as prima_nota_id, pn.data, (-pn.importo)::numeric(12,2) as importo, pn.nota,
  coalesce(a.assegnato, 0)::numeric(12,2) as assegnato,
  (-pn.importo - coalesce(a.assegnato, 0))::numeric(12,2) as residuo
from public.prima_nota pn
left join lateral (select sum(x.importo) as assegnato from public.rimborsi_carte_personali x where x.prima_nota_id = pn.id and x.annullato_il is null) a on true
where pn.registro = 'cassa' and pn.annullato_il is null and pn.importo < 0
  and (pn.categoria = 'rimborso carte personali' or pn.nota ~* 'rimborso.*carte? personal');

-- Riepilogo per persona.
create or replace view public.carte_personali_riepilogo with (security_invoker = true) as
select e.intestatario, count(*)::integer as n_pagamenti, sum(e.importo)::numeric(12,2) as pagato, sum(e.rimborsato)::numeric(12,2) as rimborsato,
  sum(e.da_rimborsare)::numeric(12,2) as da_rimborsare
from public.carte_personali_elenco e
group by e.intestatario;

-- Registra un pagamento fatto con una carta personale (e, se c'è, la fattura che chiude).
create or replace function public.carta_personale_registra(p_intestatario text, p_fattura uuid, p_data date, p_importo numeric, p_descrizione text, p_fonte text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  insert into public.pagamenti_carte_personali (intestatario, fattura_id, data, importo, descrizione, fonte)
  values (btrim(p_intestatario), p_fattura, p_data, round(p_importo, 2), p_descrizione, p_fonte) returning id into v_id;
  perform public.carte_personali_abbina_rimborsi();
  return v_id;
end $$;

-- Aggancia le uscite di cassa «rimborso carte personali» ai pagamenti da rimborsare.
create or replace function public.carte_personali_abbina_rimborsi()
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer := 0; c record; p record; v_int text; v_res numeric; v_q numeric; v_n integer;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  for c in select * from public.carte_personali_rimborsi_cassa where residuo > 0.004 order by data, prima_nota_id loop
    -- a chi: il nome scritto nella nota, altrimenti l'unica persona con qualcosa da rimborsare
    select count(*), min(e.intestatario) into v_n, v_int
    from (select distinct intestatario from public.carte_personali_elenco where da_rimborsare > 0.004 and c.nota ilike '%' || split_part(intestatario, ' ', 1) || '%') e;
    if v_n <> 1 then
      select count(*), min(e.intestatario) into v_n, v_int from (select distinct intestatario from public.carte_personali_elenco where da_rimborsare > 0.004) e;
      if v_n <> 1 then continue; end if;
    end if;
    v_res := c.residuo;
    while v_res > 0.004 loop
      select * into p from public.carte_personali_elenco e
        where e.intestatario = v_int and e.da_rimborsare > 0.004
        order by (abs(e.da_rimborsare - v_res) < 0.005) desc, e.data, e.id limit 1;
      exit when not found;
      v_q := least(v_res, p.da_rimborsare);
      insert into public.rimborsi_carte_personali (pagamento_id, prima_nota_id, importo, esito, motivo)
      values (p.id, c.prima_nota_id, v_q, 'automatico',
        'uscita di cassa del ' || to_char(c.data, 'DD/MM/YYYY') || ' di ' || c.importo || ' € «rimborso carte personali» agganciata al pagamento del ' || to_char(p.data, 'DD/MM/YYYY') || ' di ' || p.importo || ' € (' || v_int || ')');
      v_res := v_res - v_q; n := n + 1;
    end loop;
  end loop;
  return n;
end $$;

-- Registra il rimborso come uscita di Prima nota cassa (dal contante prelevato) e lo aggancia ai pagamenti.
create or replace function public.rimborso_carte_personali_registra(p_intestatario text, p_data date, p_importo numeric, p_nota text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_importo is null or p_importo <= 0 then raise exception 'importo non valido'; end if;
  insert into public.prima_nota (registro, data, importo, riferimento, metodo, esito, nota, fonte, categoria)
  values ('cassa', p_data, -round(p_importo, 2), '', 'contanti', 'dichiarato',
    'Rimborso carte personali a ' || btrim(p_intestatario) || coalesce(': ' || nullif(btrim(p_nota), ''), ''), 'rimborso carte personali', 'rimborso carte personali')
  returning id into v_id;
  perform public.carte_personali_abbina_rimborsi();
  return v_id;
end $$;

revoke all on function public.carta_personale_registra(text, uuid, date, numeric, text, text) from public, anon;
revoke all on function public.carte_personali_abbina_rimborsi() from public, anon;
revoke all on function public.rimborso_carte_personali_registra(text, date, numeric, text) from public, anon;
grant execute on function public.carta_personale_registra(text, uuid, date, numeric, text, text) to authenticated;
grant execute on function public.carte_personali_abbina_rimborsi() to authenticated;
grant execute on function public.rimborso_carte_personali_registra(text, date, numeric, text) to authenticated;

select cron.schedule('carte-personali-rimborsi', '*/15 * * * *', $cron$select public.carte_personali_abbina_rimborsi()$cron$);

-- La fattura pagata con una carta personale risulta pagata («pagata_carta_personale»): nuova colonna «carte_personali» in fondo alla vista.
create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
 WITH m AS (
         SELECT fornitori_anagrafica.partita_iva,
            chiave_nome(fornitori_anagrafica.nome) AS nome_chiave,
            fornitori_anagrafica.metodo,
            1 AS priorita
           FROM fornitori_anagrafica
          WHERE (fornitori_anagrafica.metodo IS NOT NULL)
        UNION ALL
         SELECT fornitori_metodi_pagamento.partita_iva,
            chiave_nome(fornitori_metodi_pagamento.nome) AS chiave_nome,
            fornitori_metodi_pagamento.metodo,
            2
           FROM fornitori_metodi_pagamento
        ), f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE ((b.fattura_id = f.id) AND (b.annullato_il IS NULL))), (0)::numeric) AS collegato,
            COALESCE(( SELECT sum((- p.importo)) AS sum
                   FROM prima_nota p
                  WHERE ((p.fattura_id = f.id) AND (p.annullato_il IS NULL) AND (p.esito = 'dichiarato'::text))), (0)::numeric) AS dichiarato,
            COALESCE(( SELECT sum(c.importo) AS sum
                   FROM fatture_compensate c
                  WHERE ((c.fattura_id = f.id) AND c.valido)), (0)::numeric) AS compensato,
            COALESCE(( SELECT sum(cp.importo) AS sum
                   FROM pagamenti_carte_personali cp
                  WHERE ((cp.fattura_id = f.id) AND (cp.annullato_il IS NULL))), (0)::numeric) AS carte_personali
           FROM (fatture f
             JOIN soggetti s ON ((s.id = f.soggetto_id)))
          WHERE ((f.verso = 'ricevuta'::text) AND (f.data >= '2026-01-01'::date) AND (NOT COALESCE(f.nota_credito, false)))
        ), x AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            f.denominazione,
            f.partita_iva,
            f.totale,
            f.dovuto,
            f.collegato,
            f.dichiarato,
            f.compensato,
            f.carte_personali,
            COALESCE(mp.metodo, mn.metodo) AS metodo
           FROM ((f
             LEFT JOIN LATERAL ( SELECT m.metodo
                   FROM m
                  WHERE (m.partita_iva = f.partita_iva)
                  ORDER BY m.priorita
                 LIMIT 1) mp ON (true))
             LEFT JOIN LATERAL ( SELECT m.metodo
                   FROM m
                  WHERE ((m.partita_iva IS NULL) AND (m.nome_chiave = chiave_nome(f.denominazione)))
                  ORDER BY m.priorita
                 LIMIT 1) mn ON (true))
        )
 SELECT id,
    numero,
    data,
    soggetto_id,
    denominazione,
    partita_iva,
    totale,
    dovuto,
    collegato,
    metodo,
        CASE
            WHEN (collegato >= (dovuto - 0.005)) THEN 'pagata_in_banca'::text
            WHEN (((collegato + dichiarato) >= (dovuto - 0.005)) AND (dichiarato > (0)::numeric)) THEN 'pagata_dichiarata'::text
            WHEN ((compensato > (0)::numeric) AND (((collegato + dichiarato) + compensato) >= (dovuto - 0.005))) THEN 'compensata_nota_credito'::text
            WHEN ((carte_personali > (0)::numeric) AND ((((collegato + dichiarato) + compensato) + carte_personali) >= (dovuto - 0.005))) THEN 'pagata_carta_personale'::text
            WHEN ((((collegato + dichiarato) + carte_personali) >= (dovuto - 0.105)) AND (((collegato + dichiarato) + carte_personali) > (0)::numeric)) THEN 'pagata_differenza_minima'::text
            WHEN (((collegato + dichiarato) + carte_personali) > (0)::numeric) THEN 'pagata_in_parte'::text
            WHEN (metodo = 'non si paga'::text) THEN 'non_da_pagare'::text
            WHEN (metodo = 'cassa'::text) THEN 'cassa_dichiarata'::text
            WHEN (metodo IS NULL) THEN 'senza_metodo'::text
            WHEN (metodo = 'misto'::text) THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato,
    carte_personali
   FROM x;

-- Cromo ET2070: pagata per errore con la carta personale di Valerio; la società rimborsa (titolare, 20/11/2026).
insert into public.pagamenti_carte_personali (intestatario, fattura_id, data, importo, descrizione, fonte)
select 'Valerio Ceraldi', f.id, date '2026-03-20', 424.56,
  'Cromo SRL fattura ET2070: pagata per errore con la carta di credito personale di Valerio (nota dell''app Fatture Ceraldi del 20/03/2026); la società deve rimborsarlo (titolare, 20/11/2026)',
  'backup app Fatture Ceraldi del 20/11/2026 e risposta del titolare'
from public.fatture f join public.soggetti s on s.id = f.soggetto_id
where f.numero = 'ET2070' and s.partita_iva = '11325140967'
  and not exists (select 1 from public.pagamenti_carte_personali x where x.fattura_id = f.id and x.annullato_il is null);
