-- 0267: i fornitori «Non è merce» non compaiono con i loro prodotti da associare (richiesta del titolare, 17/11/2026).
-- 1) lotti_fornitori_elenco: per i fornitori che non sono di merce niente «da associare» e niente esempi di prodotti.
-- 2) lotti_associa: rifiuta i prodotti di un fornitore che non è di merce (la coda e le proposte li escludevano già).
-- Nessuna parola di cancellazione.
create or replace view public.lotti_fornitori_elenco with (security_invoker = true) as
 SELECT lf.soggetto_id,
    s.denominazione,
    s.partita_iva,
    lf.stato,
    lf.deciso_il,
    count(a.id) AS prodotti,
    sum(a.righe) AS righe,
    max(a.ultima_data) AS ultima_fattura,
    CASE WHEN lf.stato = 'merce'::text THEN count(a.id) FILTER (WHERE a.stato = 'da_associare'::text) ELSE 0 END AS da_associare,
    CASE WHEN lf.stato = 'non_merce'::text THEN ARRAY[]::text[] ELSE (array_agg(a.descrizione ORDER BY a.righe DESC))[1:3] END AS esempi
   FROM lotti_fornitori lf
     JOIN soggetti s ON s.id = lf.soggetto_id
     LEFT JOIN articoli_fornitore a ON a.soggetto_id = lf.soggetto_id
  GROUP BY lf.soggetto_id, s.denominazione, s.partita_iva, lf.stato, lf.deciso_il;

create or replace function public.lotti_associa(p_articolo uuid, p_nome_nostro uuid default null, p_nuovo_nome text default null)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare v_id uuid;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if not exists (select 1 from public.articoli_fornitore a join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id and lf.stato = 'merce' where a.id = p_articolo) then
    raise exception 'il fornitore non è di merce: il prodotto non si associa';
  end if;
  if p_nome_nostro is not null then v_id := p_nome_nostro;
  elsif nullif(btrim(p_nuovo_nome), '') is not null then
    select id into v_id from public.nomi_nostri where lower(btrim(nome)) = lower(btrim(p_nuovo_nome));
    if v_id is null then
      insert into public.nomi_nostri(nome, creato_da) values (btrim(p_nuovo_nome), auth.jwt()->>'email') returning id into v_id;
    end if;
  else raise exception 'manca il nome nostro';
  end if;
  update public.articoli_fornitore set stato = 'associato', nome_nostro_id = v_id, deciso_il = now(), deciso_da = auth.jwt()->>'email'
  where id = p_articolo;
  return v_id;
end $function$;
