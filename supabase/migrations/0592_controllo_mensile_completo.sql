-- 0592: Controllo mensile completo (voce 5 dell'ordine di costruzione, logica del vecchio «Controllo mensile», docs/logiche_vecchio/01 §5), su richiesta del titolare (21/11/2026).
-- Fa raccontare lo stesso mese a più fonti: corrispettivi (XML), POS (SumUp e Numia), conto SumUp (accrediti e commissioni), cassa e versamenti in banca. Non risolve nulla: mostra e dà un esito.
-- Esiti (come il vecchio): chiuso / da verificare / intervento / nessun dato. Registratore: intervento se un giorno ha XML sotto il POS oltre 0,50 € (o altro scarto di Coerenza POS), da verificare se mancano corrispettivi con POS.
-- SumUp: intervento se manca un accredito che il resoconto dovrebbe coprire, da verificare se il resoconto non arriva ancora. Cassa: da verificare se il saldo a fine mese è negativo (entrate o versamenti non registrati).
-- Differenza contanti XML-cassa: nel nuovo la cassa prende i contanti direttamente dai corrispettivi (nessuna scrittura a mano), quindi coincidono per costruzione.
create or replace view public.controllo_mensile_giorni with (security_invoker = true) as
with c as (
  select e.data, count(*) as chiusure, sum(e.venduto) as venduto, sum(e.contanti_effettivi) as contanti, sum(e.pagato_elettronico) as elettronico_xml,
         sum(coalesce(e.annulli_lordi, 0) + coalesce(e.resi_lordi, 0)) as annulli, sum(coalesce(e.non_riscosso, 0)) as non_riscosso, sum(coalesce(e.documenti_commerciali, 0)) as documenti
  from public.corrispettivi_elenco e where e.data >= date '2026-01-01' group by e.data
), v as (
  select m.data_contabile as data, sum(m.importo) as versato
  from public.movimenti_banca m
  where m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid and m.descrizione ilike '%vers%contanti%' and m.data_contabile >= date '2026-01-01'
  group by m.data_contabile
), g as (
  select data from c union select data from v union select data from public.coerenza_pos_giornaliera where data >= date '2026-01-01'
)
select g.data, c.chiusure, c.venduto, c.contanti, c.elettronico_xml, c.annulli, c.non_riscosso, c.documenti,
       p.numia, p.sumup, (p.pos_totale - coalesce(p.pos_giorni_uniti, 0)) as pos_totale, p.pos_giorni_uniti, p.differenza as differenza_pos, p.esito as esito_pos,
       v.versato as versamento,
       s.vendite as sumup_incassato, s.accreditato as sumup_accreditato, s.commissione as sumup_commissione, s.stato as sumup_stato, s.credito_aperto as sumup_credito_aperto,
       cs.saldo as saldo_cassa
from g
left join c on c.data = g.data
left join v on v.data = g.data
left join public.coerenza_pos_giornaliera p on p.data = g.data
left join public.pos_crediti_sumup s on s.data = g.data
left join public.cassa_saldo_giornaliero cs on cs.data = g.data;
alter view public.controllo_mensile_giorni set (security_invoker = true);

create or replace view public.controllo_mensile_mesi with (security_invoker = true) as
with a as (
  select to_char(data, 'YYYY-MM') as mese,
         count(*) filter (where chiusure is not null) as giorni_con_corrispettivo,
         sum(venduto) as venduto, sum(contanti) as contanti, sum(elettronico_xml) as elettronico_xml, sum(annulli) as annulli, sum(non_riscosso) as non_riscosso, sum(documenti) as documenti,
         sum(numia) as pos_numia, sum(sumup) as pos_sumup, sum(pos_totale) as pos_totale,
         sum(differenza_pos) filter (where esito_pos not in ('chiusa_col_giorno_dopo', 'senza_corrispettivo', 'fonte_bancaria_mancante')) as differenza_pos,
         count(*) filter (where esito_pos = 'da_verificare') as giorni_da_verificare,
         count(*) filter (where esito_pos = 'senza_corrispettivo') as giorni_senza_corrispettivo,
         count(*) filter (where esito_pos = 'chiusa_col_giorno_dopo') as giorni_uniti,
         sum(versamento) as versamenti,
         sum(sumup_incassato) as sumup_incassato, sum(sumup_accreditato) as sumup_accreditato, sum(sumup_commissione) as sumup_commissioni, sum(sumup_credito_aperto) as sumup_credito_aperto,
         count(*) filter (where sumup_stato = 'mancante') as sumup_mancanti, count(*) filter (where sumup_stato = 'in_attesa') as sumup_in_attesa
  from public.controllo_mensile_giorni group by 1
)
select a.*,
       (select cs.saldo from public.cassa_saldo_giornaliero cs where cs.data = least(((a.mese || '-01')::date + interval '1 month - 1 day')::date, current_date)) as saldo_cassa_fine,
       case when a.giorni_con_corrispettivo = 0 and coalesce(a.pos_totale, 0) = 0 then 'nessun_dato'
            when a.giorni_da_verificare > 0 then 'intervento'
            when a.giorni_senza_corrispettivo > 0 then 'verificare' else 'chiuso' end as esito_registratore,
       case when coalesce(a.sumup_incassato, 0) = 0 then 'nessun_dato'
            when a.sumup_mancanti > 0 then 'intervento'
            when a.sumup_in_attesa > 0 then 'verificare' else 'chiuso' end as esito_sumup
from a;
alter view public.controllo_mensile_mesi set (security_invoker = true);
grant select on public.controllo_mensile_giorni, public.controllo_mensile_mesi to authenticated;
