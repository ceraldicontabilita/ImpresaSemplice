-- Estratti per conto, con il controllo di continuita': il saldo iniziale di un estratto
-- deve essere il saldo finale del precedente dello stesso conto.
create view public.estratti_elenco with (security_invoker = true) as
select e.id, e.conto_id, c.banca, c.iban, e.data_inizio, e.data_fine, e.saldo_iniziale, e.saldo_finale,
       (select count(*) from public.movimenti_banca m where m.estratto_id = e.id) as movimenti,
       (select coalesce(sum(m.importo) filter (where m.importo > 0), 0) from public.movimenti_banca m where m.estratto_id = e.id) as entrate,
       (select coalesce(sum(m.importo) filter (where m.importo < 0), 0) from public.movimenti_banca m where m.estratto_id = e.id) as uscite,
       lag(e.saldo_finale) over w as saldo_finale_precedente,
       lag(e.data_fine) over w as fine_precedente,
       d.nome_file,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = e.documento_id order by p.id limit 1) as drive_id
from public.estratti e
join public.conti c on c.id = e.conto_id
join public.documenti d on d.id = e.documento_id
window w as (partition by e.conto_id order by e.data_fine);

create view public.conti_riepilogo with (security_invoker = true) as
select c.id, c.banca, c.iban, c.intestazione,
       count(x.id) as estratti,
       min(x.data_inizio) as dal, max(x.data_fine) as al,
       (array_agg(x.saldo_finale order by x.data_fine desc))[1] as ultimo_saldo,
       count(*) filter (where x.saldo_finale_precedente is not null and x.saldo_finale_precedente <> x.saldo_iniziale) as salti_di_saldo,
       sum(x.movimenti) as movimenti
from public.conti c
left join public.estratti_elenco x on x.conto_id = c.id
group by c.id;

create view public.caricamento_estratti with (security_invoker = true) as
select coalesce(esito, 'in coda') as esito, coalesce(motivo, '') as motivo, count(*) as file
from public.drive_pdf group by 1, 2;

grant select on public.estratti_elenco, public.conti_riepilogo, public.caricamento_estratti to authenticated;
revoke all on public.estratti_elenco, public.conti_riepilogo, public.caricamento_estratti from anon;
