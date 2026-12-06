-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: vista magazzino_articoli (lotti raggruppati per articolo del fornitore, anche senza nome nostro;
-- 678 articoli in giacenza) e RPC magazzino_preleva(righe[], quantità, nota, chiave): scarica dai lotti più vecchi, idempotente, giacenza insufficiente = rifiutato.
-- Magazzino ridisegnato: tre azioni distinte per articolo (Preleva = esce ora; Ordina = carrello, la giacenza non cambia; Butta = smaltimento con motivo),
-- schede In magazzino / Carrello / Movimenti. Provata con rollback: 33,649 → 32,149 dopo un prelievo di 1,5; ripetizione = «già registrato».
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113085317) ──
-- Magazzino chiaro: tre azioni distinte per ogni articolo. PRELEVA = esce dal magazzino adesso (scarico dai lotti più vecchi); ORDINA = va nel carrello, la giacenza non cambia;
-- SMALTISCI = si butta, con motivo. La vista raggruppa i lotti per articolo del fornitore, anche senza nome nostro.
create or replace view public.magazzino_articoli with (security_invoker = true) as
with l as (
  select ml.*, public.lotti_chiave(ml.descrizione) as chiave from public.magazzino_lotti ml where ml.giacenza > 0)
select l.soggetto_id, l.chiave, (array_agg(l.descrizione order by l.data_fattura desc, l.riga_id desc))[1] as descrizione, l.fornitore, l.unita,
       sum(l.giacenza) as giacenza, count(*) as lotti, min(l.data_fattura) as prima_data, max(l.data_fattura) as ultima_data,
       (array_agg(l.nome_nostro_id) filter (where l.nome_nostro_id is not null))[1] as nome_nostro_id,
       max(l.nome_nostro) as nome_nostro,
       array_agg(l.riga_id order by l.data_fattura, l.riga_id) as righe,
       (select fr.prezzo_unitario from public.fatture_righe fr where fr.id = (array_agg(l.riga_id order by l.data_fattura desc, l.riga_id desc))[1]) as ultimo_prezzo,
       coalesce((select sum(c.quantita) from public.ordini_carrello c where c.soggetto_id = l.soggetto_id and c.articolo_chiave = l.chiave and c.ordine_id is null and c.rimossa_il is null), 0) as in_carrello
from l group by l.soggetto_id, l.chiave, l.fornitore, l.unita;
grant select on public.magazzino_articoli to authenticated;
revoke all on public.magazzino_articoli from anon;

create or replace function public.magazzino_preleva(p_righe bigint[], p_quantita numeric, p_nota text, p_chiave uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_resto numeric := p_quantita; v_tot numeric; v_r bigint; l record; v_prendo numeric; v_mov jsonb := '[]'::jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 or p_quantita <> round(p_quantita, 3) then raise exception 'la quantità deve essere positiva (al massimo tre decimali)'; end if;
  if p_chiave is null then raise exception 'manca la chiave del comando'; end if;
  if coalesce(cardinality(p_righe), 0) = 0 then raise exception 'nessun lotto indicato'; end if;
  if exists (select 1 from public.magazzino_movimenti where chiave = p_chiave and tipo = 'scarico') then return jsonb_build_object('esito', 'gia_registrato'); end if;
  perform pg_advisory_xact_lock(hashtext('prelievo_' || p_righe[1]::text));
  select coalesce(sum(giacenza), 0) into v_tot from public.magazzino_lotti where riga_id = any (p_righe) and giacenza > 0;
  if v_tot < p_quantita then return jsonb_build_object('esito', 'giacenza_insufficiente', 'disponibile', v_tot); end if;
  foreach v_r in array p_righe loop
    exit when v_resto <= 0;
    select riga_id, giacenza, unita into l from public.magazzino_lotti where riga_id = v_r;
    continue when not found or l.giacenza <= 0;
    v_prendo := least(l.giacenza, v_resto);
    insert into public.magazzino_movimenti (riga_id, tipo, quantita, unita, metodo, origine, chiave, operatore)
    values (v_r, 'scarico', v_prendo, l.unita, 'fifo', 'prelievo' || coalesce(': ' || nullif(btrim(p_nota), ''), ''), p_chiave, coalesce(auth.jwt()->>'email', 'sistema'));
    v_resto := v_resto - v_prendo; v_mov := v_mov || jsonb_build_object('riga_id', v_r, 'quantita', v_prendo);
  end loop;
  return jsonb_build_object('esito', 'prelevato', 'movimenti', v_mov);
end $$;
revoke all on function public.magazzino_preleva(bigint[], numeric, text, uuid) from public, anon;
grant execute on function public.magazzino_preleva(bigint[], numeric, text, uuid) to authenticated;
