-- Prima Nota: metodo del titolare, validità prospettica, residui e conferme concorrenti.
alter table public.fornitori_anagrafica add column metodo_valido_dal timestamptz;

create function public.data_decisione_metodo_fornitore() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.metodo_valido_dal := case when new.metodo is not null then now() end;
  elsif new.metodo is distinct from old.metodo then
    new.metodo_valido_dal := now();
  end if;
  return new;
end
$$;
create trigger data_decisione_metodo before insert or update of metodo on public.fornitori_anagrafica
for each row execute function public.data_decisione_metodo_fornitore();
revoke all on function public.data_decisione_metodo_fornitore() from public, anon, authenticated;

create or replace view public.fatture_pagamento_controllo with (security_invoker=true) as
 WITH f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            s.codice_fiscale,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE b.fattura_id = f.id AND b.annullato_il IS NULL), 0::numeric) AS collegato,
            COALESCE(( SELECT sum(- p.importo) AS sum
                   FROM prima_nota p
                  WHERE p.fattura_id = f.id AND p.annullato_il IS NULL AND p.esito = 'dichiarato'::text), 0::numeric) AS dichiarato,
            COALESCE(( SELECT sum(c.importo) AS sum
                   FROM fatture_compensate c
                  WHERE c.fattura_id = f.id AND c.valido), 0::numeric) AS compensato,
            COALESCE(( SELECT sum(cp.importo) AS sum
                   FROM pagamenti_carte_personali cp
                  WHERE cp.fattura_id = f.id AND cp.annullato_il IS NULL), 0::numeric) AS carte_personali
           FROM fatture f
             JOIN soggetti s ON s.id = f.soggetto_id
          WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-01-01'::date AND NOT COALESCE(f.nota_credito, false)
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
            CASE WHEN esatta.chiave IS NOT NULL THEN esatta.metodo ELSE canonica.metodo END AS metodo,
            CASE WHEN esatta.chiave IS NOT NULL THEN esatta.metodo_valido_dal ELSE canonica.metodo_valido_dal END AS metodo_valido_dal
           FROM f
           LEFT JOIN fornitori_anagrafica esatta ON esatta.soggetto_id = f.soggetto_id
           LEFT JOIN LATERAL (
             SELECT min(a.metodo) AS metodo, min(a.metodo_valido_dal) AS metodo_valido_dal
             FROM fornitori_anagrafica a
             WHERE esatta.chiave IS NULL AND nullif(f.partita_iva,'') = a.partita_iva
             HAVING count(*) = 1 AND bool_and(coalesce(nullif(f.codice_fiscale,'') = nullif(a.codice_fiscale,''), false))
           ) canonica ON true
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
            WHEN collegato >= (dovuto - 0.005) THEN 'pagata_in_banca'::text
            WHEN (collegato + dichiarato) >= (dovuto - 0.005) AND dichiarato > 0::numeric THEN 'pagata_dichiarata'::text
            WHEN compensato > 0::numeric AND (collegato + dichiarato + compensato) >= (dovuto - 0.005) THEN 'compensata_nota_credito'::text
            WHEN carte_personali > 0::numeric AND (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.005) THEN 'pagata_carta_personale'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.105) AND (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_differenza_minima'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_in_parte'::text
            WHEN metodo = 'non si paga'::text THEN 'non_da_pagare'::text
            WHEN metodo = 'cassa'::text AND (EXISTS ( SELECT 1
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = x.id)) THEN 'pagata_contanti'::text
            WHEN metodo = 'cassa'::text THEN 'cassa_da_verificare'::text
            WHEN metodo IS NULL THEN 'senza_metodo'::text
            WHEN metodo = 'misto'::text THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato,
    carte_personali,
    metodo_valido_dal
   FROM x;

create or replace view public.fatture_da_pagare with (security_invoker=true) as
select c.id, c.numero, c.data, c.denominazione as fornitore, c.soggetto_id,
       round(c.dovuto - c.collegato - c.dichiarato - c.compensato - c.carte_personali, 2)::numeric(14,2) as importo,
       current_date - c.data as giorni, c.stato, c.metodo
from public.fatture_pagamento_controllo c
where c.stato in ('banca_da_collegare','misto_da_decidere','pagata_in_parte','senza_metodo','cassa_da_verificare')
  and c.metodo is distinct from 'non si paga'
  and c.dovuto > c.collegato + c.dichiarato + c.compensato + c.carte_personali;

create unique index prima_nota_fattura_cassa_automatica on public.prima_nota(fattura_id)
where fonte='metodo del fornitore (anagrafica)';

create or replace function public.fatture_cassa_da_metodo()
returns integer language plpgsql security definer set search_path=public as $$
declare
  v_dal timestamptz;
  v_id uuid;
  v_righe integer;
  v_totale integer := 0;
begin
  select valore::timestamptz into v_dal from public.impostazioni where chiave='cassa_automatica_dal';
  if v_dal is null then return 0; end if;
  for v_id in
    select f.id from public.fatture f join public.fatture_pagamento_controllo c on c.id=f.id
    where c.stato='cassa_da_verificare' and f.creato_il >= greatest(v_dal, c.metodo_valido_dal)
      and c.data <= (now() at time zone 'Europe/Rome')::date and c.dovuto > 0
    order by f.id for update of f skip locked
  loop
    insert into public.prima_nota(registro,data,importo,fattura_id,metodo,esito,nota,fonte,categoria)
    select 'cassa', c.data, -round(c.dovuto,2), c.id, 'contanti', 'dichiarato',
           'Contanti da metodo scelto dal titolare nella scheda fornitore', 'metodo del fornitore (anagrafica)', 'Fatture'
    from public.fatture_pagamento_controllo c join public.fatture f on f.id=c.id
    where c.id=v_id and c.stato='cassa_da_verificare' and c.metodo='cassa'
      and f.creato_il >= greatest(v_dal,c.metodo_valido_dal)
      and not exists (select 1 from public.assegni_fatture af join public.assegni a on a.id=af.assegno_id
                      where af.fattura_id=c.id and a.stato_ciclo not in ('annullato','stornato','respinto','sostituito'))
      and not exists (select 1 from public.provvisori_decisioni p where p.fattura_id=c.id and p.annullato_il is null)
    on conflict (fattura_id) where fonte='metodo del fornitore (anagrafica)' do nothing;
    get diagnostics v_righe = row_count;
    v_totale := v_totale + v_righe;
  end loop;
  return v_totale;
end
$$;

CREATE OR REPLACE FUNCTION public.provvisorio_conferma_cassa(p_fattura uuid, p_data date, p_importo numeric, p_motivo text DEFAULT NULL::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_f record; v_resta numeric; v_stato text; v_metodo text; v_id bigint;
  v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select f.id, f.data, f.numero into v_f from public.fatture f where f.id = p_fattura and f.verso = 'ricevuta' for update;
  if not found then raise exception 'Fattura ricevuta non trovata'; end if;
  select round(c.dovuto - c.collegato - c.dichiarato - c.compensato - c.carte_personali, 2), c.stato, c.metodo into v_resta, v_stato, v_metodo from public.fatture_pagamento_controllo c where c.id = p_fattura;
  if v_metodo = 'non si paga' or v_stato is null or v_stato in ('pagata_differenza_minima', 'pagata_in_banca', 'pagata_dichiarata', 'pagata_contanti', 'pagata_carta_personale', 'compensata_nota_credito', 'non_da_pagare') then
    raise exception 'Questa fattura non ha più nulla da pagare o non è da pagare';
  end if;
  if v_metodo is null then raise exception 'Imposta il metodo nella scheda del fornitore prima di confermare il pagamento'; end if;
  if v_metodo = 'banca' then raise exception 'Il fornitore è banca: collega il movimento oppure verifica il metodo nella scheda'; end if;
  if p_importo is null or p_importo <= 0 then raise exception 'Importo non valido'; end if;
  if p_importo > v_resta + 0.005 then raise exception 'L''importo supera quanto resta da pagare (% €)', v_resta; end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > v_oggi then raise exception 'La data deve essere dal 01/01/2026 a oggi'; end if;
  if p_data < v_f.data then raise exception 'Il pagamento non può essere prima della data della fattura'; end if;
  if p_data <> v_oggi and length(trim(coalesce(p_motivo, ''))) < 5 then raise exception 'La data è diversa da oggi: scrivi il motivo'; end if;
  insert into public.prima_nota (registro, data, importo, fattura_id, metodo, esito, nota, fonte, categoria)
  values ('cassa', p_data, -round(p_importo, 2), p_fattura, 'contanti', 'dichiarato',
          'pagata in contanti: conferma del titolare dal Provvisori' || coalesce(' · ' || nullif(trim(p_motivo), ''), ''),
          'conferma dal Provvisori (titolare)', 'Fatture')
  returning id into v_id;
  update public.provvisori_decisioni set annullato_il = now(), annullato_motivo = 'sostituita dalla conferma in cassa' where fattura_id = p_fattura and annullato_il is null;
  return v_id;
end $function$
;

CREATE OR REPLACE FUNCTION public.provvisorio_conferma_divisione(p_fattura uuid, p_data date, p_importo_cassa numeric, p_motivo text DEFAULT NULL::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_resta numeric; v_id bigint;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  perform id from public.fatture where id = p_fattura for update;
  select round(c.dovuto - c.collegato - c.dichiarato - c.compensato - c.carte_personali, 2) into v_resta from public.fatture_pagamento_controllo c where c.id = p_fattura;
  if v_resta is null then raise exception 'Fattura non trovata'; end if;
  if p_importo_cassa is null or p_importo_cassa <= 0 then raise exception 'Importo in cassa non valido'; end if;
  if p_importo_cassa >= v_resta - 0.005 then
    raise exception 'La parte in cassa deve essere minore di quanto resta (% €): per pagare tutto in cassa usa «Pagata in cassa»', replace(v_resta::text, '.', ',');
  end if;
  v_id := public.provvisorio_conferma_cassa(p_fattura, p_data, p_importo_cassa, p_motivo);
  update public.prima_nota set nota = nota || ' · parte di una divisione cassa + banca' where id = v_id;
  insert into public.provvisori_decisioni (fattura_id, esito, nota)
  values (p_fattura, 'attesa_banca', 'Divisione: ' || replace(round(p_importo_cassa, 2)::text, '.', ',') || ' € pagati in cassa, restano ' || replace(round(v_resta - p_importo_cassa, 2)::text, '.', ',') || ' € da pagare in banca');
  return v_id;
end $function$
;
