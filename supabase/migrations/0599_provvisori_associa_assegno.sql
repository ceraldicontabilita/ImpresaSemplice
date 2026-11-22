-- 0599: Provvisori, «Associa assegno» (voce 6, `/associa-assegno` e `/assegni-proposti` del vecchio gestionale)
-- 1) vista degli assegni che potrebbero pagare una fattura provvisoria: stesso fornitore (soggetto o nome del beneficiario) o stesso importo,
--    con quanto dell'assegno è ancora libero. L'associazione si fa con assegno_associa_fattura (già esistente, con i suoi controlli).
-- 2) fatture_provvisori: una fattura con un assegno associato sta «in attesa della banca» (l'assegno non è una prova: la prova è l'addebito in banca)
--    e mostra i numeri degli assegni associati.
create or replace view public.fatture_assegni_proposti with (security_invoker = true) as
select p.fattura_id, r.id as assegno_id, r.numero as assegno_numero, r.stato_ciclo, r.data_emissione, r.beneficiario, r.importo,
       round(r.importo - coalesce(r.quota_assegnata, 0), 2) as libero,
       round(least(r.importo - coalesce(r.quota_assegnata, 0), p.resta), 2) as quota_proposta,
       case when (r.soggetto_id = p.soggetto_id or (r.soggetto_id is null and r.beneficiario is not null and chiave_nome(r.beneficiario) = chiave_nome(p.denominazione)))
                  and abs(r.importo - coalesce(r.quota_assegnata, 0) - p.resta) < 0.02 then 'stesso fornitore e stesso importo'
            when r.soggetto_id = p.soggetto_id or (r.soggetto_id is null and r.beneficiario is not null and chiave_nome(r.beneficiario) = chiave_nome(p.denominazione)) then 'stesso fornitore'
            else 'stesso importo' end as perche,
       r.stato_bancario, r.foto_presente
  from public.fatture_provvisori p
  join public.assegni_registro r on r.importo is not null
   and r.stato_ciclo not in ('annullato', 'stornato', 'respinto', 'sostituito', 'archiviato', 'disponibile')
   and r.importo - coalesce(r.quota_assegnata, 0) > 0.005
   and not (p.fattura_id = any (coalesce(r.fatture_ids, '{}'::uuid[])))
   and ((r.soggetto_id = p.soggetto_id)
        or (r.soggetto_id is null and r.beneficiario is not null and chiave_nome(r.beneficiario) = chiave_nome(p.denominazione))
        or abs(r.importo - coalesce(r.quota_assegnata, 0) - p.resta) < 0.02);
grant select on public.fatture_assegni_proposti to authenticated;

create or replace view public.fatture_provvisori with (security_invoker = true) as
select d.fattura_id, d.numero, d.data, d.soggetto_id, d.denominazione, d.stato, d.metodo, d.dovuto, d.collegato, d.dichiarato, d.resta,
       d.scadenza, d.modalita_nome, d.classe, d.perche,
       x.esito as decisione, x.nota as decisione_nota, x.creato_il as decisione_il, x.utente as decisione_utente,
       case when x.esito = 'dubbio' then 'dubbio'
            when x.esito = 'da_decidere' then 'da_decidere'
            when x.esito = 'attesa_banca' then 'attesa_banca'
            when ass.elenco is not null then 'attesa_banca'
            when d.stato = 'cassa_da_verificare' then 'cassa'
            when d.stato = 'banca_da_collegare' then 'attesa_banca'
            when d.stato = 'pagata_in_parte' then 'parziale'
            else 'da_decidere' end as gruppo,
       ass.elenco as assegni_associati
  from public.fatture_da_collegare_dettaglio d
  left join lateral (select p.esito, p.nota, p.creato_il, p.utente from public.provvisori_decisioni p
                      where p.fattura_id = d.fattura_id and p.annullato_il is null order by p.id desc limit 1) x on true
  left join lateral (select string_agg(a.numero || ' (' || replace(af.importo::text, '.', ',') || ' €)', ', ' order by a.numero) as elenco
                       from public.assegni_fatture af join public.assegni a on a.id = af.assegno_id
                      where af.fattura_id = d.fattura_id and a.stato_ciclo not in ('annullato', 'stornato', 'respinto', 'sostituito')) ass on true;
