-- Viste per le pagine F24, 770 e Cedolini (sola lettura, per gli utenti ammessi).

create policy lettura_ammessi on public.dichiarazioni_770 for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.d770_quadri for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.d770_righi for select to authenticated using ((select public.ammesso()));

alter view public.controllo_770 set (security_invoker = true);
grant select on public.controllo_770 to authenticated;

-- F24: un versamento per riga, con il file originale
create view public.f24_elenco with (security_invoker = true) as
select f.id, f.data_versamento, f.protocollo, f.modello, f.saldo, f.totale_debito, f.totale_credito, f.abi, f.cab,
       case when f.fonte like 'F24 allo sportello%' then 'sportello' else 'telematico' end as canale,
       (select count(*) from public.f24_righe r where r.f24_id = f.id) as righe,
       (select string_agg(distinct r.sezione, ', ') from public.f24_righe r where r.f24_id = f.id) as sezioni,
       d.nome_file,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id
from public.f24 f join public.documenti d on d.id = f.documento_id;
grant select on public.f24_elenco to authenticated;

-- 770: dichiarazioni con il riepilogo dell'esito dei righi
create view public.dichiarazioni_770_elenco with (security_invoker = true) as
select d.id, d.identificativo, d.data_invio, d.anno_modello, d.anno_imposta,
       (select string_agg(q.quadro || q.modulo, ' ' order by q.quadro, q.modulo) from public.d770_quadri q where q.dichiarazione_id = d.id) as quadri,
       (select count(*) from public.controllo_770 c where c.identificativo = d.identificativo) as righi,
       (select count(*) from public.controllo_770 c where c.identificativo = d.identificativo and c.esito = 'pagato') as pagati,
       (select count(*) from public.controllo_770 c where c.identificativo = d.identificativo and c.esito in ('non versato', 'F24 non trovato', 'in ritardo senza ravvedimento')) as da_guardare
from public.dichiarazioni_770 d;
grant select on public.dichiarazioni_770_elenco to authenticated;

-- Cedolini con il file originale
create view public.cedolini_elenco with (security_invoker = true) as
select c.id, c.codice_fiscale, c.nominativo, c.anno, c.mese, c.netto, c.formato,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = c.documento_id order by p.id limit 1) as drive_id
from public.cedolini c;
grant select on public.cedolini_elenco to authenticated;
