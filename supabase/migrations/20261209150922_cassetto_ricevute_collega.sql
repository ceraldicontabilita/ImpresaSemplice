-- Collega l'elenco AdE delle fatture ricevute a quanto già nel gestionale (titolare, 09/12/2026).
-- Abbinamento esatto: partita IVA del fornitore + numero + data di emissione, e solo se il risultato è unico.
--   fattura_id        → fatture (verso ricevuta) del soggetto con quella partita IVA
--   xml_documento_id  → documento della fattura registrata, oppure originale XML letto nello storico prezzi
--   stato             → 'registrata' (in fatture) · 'solo_storico' (XML in archivio, letto per i prezzi) · 'mancante'
-- Idempotente: si può rilanciare dopo ogni giro dello storico.
create or replace function public.cassetto_ricevute_collega()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_aggiornate integer;
begin
  with f as (
    select c.sdi_id, min(fa.id::text)::uuid as fattura_id, min(fa.documento_id::text)::uuid as documento_id
    from public.cassetto_fatture_ricevute c
    join public.soggetti s on s.partita_iva = c.piva_fornitore
    join public.fatture fa on fa.soggetto_id = s.id and fa.verso = 'ricevuta'
      and upper(trim(fa.numero)) = upper(trim(c.numero)) and fa.data = c.data_emissione
    group by c.sdi_id
    having count(distinct fa.id) = 1
  ), st as (
    select c.sdi_id, min(p.documento_id::text)::uuid as documento_id
    from public.cassetto_fatture_ricevute c
    join (select distinct documento_id, piva_fornitore, numero, data from public.prezzi_acquisto_storico) p
      on p.piva_fornitore = c.piva_fornitore and upper(trim(p.numero)) = upper(trim(c.numero)) and p.data = c.data_emissione
    group by c.sdi_id
    having count(distinct p.documento_id) = 1
  ), nuovo as (
    select c.sdi_id,
           f.fattura_id,
           coalesce(f.documento_id, st.documento_id) as xml_documento_id,
           case when f.fattura_id is not null then 'registrata'
                when st.documento_id is not null then 'solo_storico'
                else 'mancante' end as stato
    from public.cassetto_fatture_ricevute c
    left join f using (sdi_id)
    left join st using (sdi_id)
  )
  update public.cassetto_fatture_ricevute c
     set fattura_id = n.fattura_id, xml_documento_id = n.xml_documento_id, stato = n.stato
    from nuovo n
   where n.sdi_id = c.sdi_id
     and (c.fattura_id is distinct from n.fattura_id
       or c.xml_documento_id is distinct from n.xml_documento_id
       or c.stato is distinct from n.stato);
  get diagnostics v_aggiornate = row_count;
  return jsonb_build_object(
    'aggiornate', v_aggiornate,
    'stati', (select jsonb_object_agg(stato, n) from (select stato, count(*) n from public.cassetto_fatture_ricevute group by stato) s));
end;
$$;

revoke all on function public.cassetto_ricevute_collega() from public, anon, authenticated;
grant execute on function public.cassetto_ricevute_collega() to service_role;
