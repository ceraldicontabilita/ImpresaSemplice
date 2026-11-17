-- 0279: correzione della regola (17/11/2026, titolare): «se escludo dal lotto non entra nelle ricette; se escludo dal magazzino escludo anche da lotti;
-- il magazzino mi serve per la lavagna o il carrello».
--  * Escludi dal magazzino  ⇒ fuori anche da Lotti.
--  * Escludi da Lotti        ⇒ il magazzino resta com'è (si può ordinare con lavagna e carrello, ma non entra in ricette e FIFO).
-- 1) fornitore_esclusioni_salva e lotti_segna_fornitore con la regola giusta.
-- 2) I 387 fornitori «Non è merce» avevano il magazzino escluso solo per la vecchia regola sbagliata: tornano nel magazzino i fornitori con almeno
--    3 articoli e almeno il 40% di merce da ordinare (bibite, detersivi, attrezzature, minuteria e monouso). Gli altri (servizi, utenze, acquisti occasionali) restano fuori.
-- Nessuna cancellazione.

create or replace function public.fornitore_esclusioni_salva(p_soggetto uuid, p_lotti_stato text, p_escludi_magazzino boolean, p_motivo text default null)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare v_prima text; v_mag_prima boolean; v_lotti text; v_mag boolean;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_lotti_stato not in ('merce', 'non_merce', 'da_decidere') then raise exception 'stato per Lotti non valido'; end if;
  perform public.fornitore_assicura(p_soggetto);
  select stato into v_prima from public.lotti_fornitori where soggetto_id = p_soggetto;
  select escluso_magazzino into v_mag_prima from public.fornitori_anagrafica where soggetto_id = p_soggetto;
  v_mag := coalesce(p_escludi_magazzino, false);
  v_lotti := case when v_mag then 'non_merce' else p_lotti_stato end;
  if v_prima is distinct from v_lotti then
    update public.lotti_fornitori set stato = v_lotti, deciso_il = now(), deciso_da = auth.jwt()->>'email',
           motivo_esclusione = case when v_lotti = 'non_merce' then nullif(btrim(p_motivo), '') else null end
     where soggetto_id = p_soggetto;
    insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
    values (p_soggetto, 'lotti', case v_lotti when 'non_merce' then true when 'merce' then false else null end, nullif(btrim(p_motivo), ''), auth.jwt()->>'email');
  elsif v_lotti = 'non_merce' and nullif(btrim(p_motivo), '') is not null then
    update public.lotti_fornitori set motivo_esclusione = btrim(p_motivo) where soggetto_id = p_soggetto;
  end if;
  if v_mag_prima is distinct from v_mag then
    update public.fornitori_anagrafica set escluso_magazzino = v_mag, aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email' where soggetto_id = p_soggetto;
    update public.lotti_fornitori set magazzino_deciso_il = now(), magazzino_deciso_da = auth.jwt()->>'email',
           motivo_magazzino = case when v_mag then nullif(btrim(p_motivo), '') else null end
     where soggetto_id = p_soggetto;
    insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
    values (p_soggetto, 'magazzino', v_mag, nullif(btrim(p_motivo), ''), auth.jwt()->>'email');
  end if;
end $function$;

create or replace function public.lotti_segna_fornitore(p_soggetto uuid, p_stato text)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_stato not in ('da_decidere', 'merce', 'non_merce') then raise exception 'stato non valido'; end if;
  perform public.fornitore_assicura(p_soggetto);
  update public.lotti_fornitori set stato = p_stato, deciso_il = now(), deciso_da = auth.jwt()->>'email' where soggetto_id = p_soggetto;
  insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, deciso_da)
  values (p_soggetto, 'lotti', case p_stato when 'non_merce' then true when 'merce' then false else null end, auth.jwt()->>'email');
  -- un fornitore escluso dal magazzino è fuori da Lotti: se torna merce, torna anche nel magazzino
  if p_stato <> 'non_merce' then
    update public.fornitori_anagrafica set escluso_magazzino = false, aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email'
     where soggetto_id = p_soggetto and coalesce(escluso_magazzino, false);
  end if;
end $function$;

-- 2) fornitori «Non è merce» con merce da ordinare: tornano nel magazzino
with a as (
  select af.soggetto_id, count(*) n,
         count(*) filter (where public.lotti_non_prodotto(af.descrizione) in ('bibite e liquori', 'detersivi e pulizia', 'attrezzature', 'minuteria e monouso')) merci
    from public.articoli_fornitore af group by 1
), daris as (
  select lf.soggetto_id from public.lotti_fornitori lf join a on a.soggetto_id = lf.soggetto_id
   where lf.stato = 'non_merce' and a.merci >= 3 and a.merci::numeric / a.n >= 0.4
), upd as (
  update public.fornitori_anagrafica fa set escluso_magazzino = false, aggiornato_il = now(), aggiornato_da = 'correzione regola magazzino 17/11/2026'
    from daris where fa.soggetto_id = daris.soggetto_id and coalesce(fa.escluso_magazzino, false)
  returning fa.soggetto_id
)
insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select soggetto_id, 'magazzino', false, 'vende merce da ordinare (lavagna e carrello)', 'correzione regola magazzino 17/11/2026' from upd;
