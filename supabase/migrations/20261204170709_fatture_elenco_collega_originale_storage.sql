-- Conserva proiezione, ordinamento delle colonne e permessi della vista esistente.
-- L'identità canonica permette di aprire l'originale verificato anche senza Drive.
create or replace view public.fatture_elenco
with (security_invoker = true)
as
select f.id, f.verso, f.tipo_documento, f.nota_credito, f.numero, f.data, f.divisa,
       s.denominazione, s.partita_iva, s.codice_fiscale,
       f.totale is not null as totale_scritto,
       (case when f.nota_credito then -1 else 1 end)::numeric * coalesce(f.totale, f.imponibile + f.imposta) as importo,
       (case when f.nota_credito then -1 else 1 end)::numeric * f.imponibile as imponibile,
       (case when f.nota_credito then -1 else 1 end)::numeric * f.imposta as imposta,
       f.ritenuta, f.causale, d.nome_file,
       (select p.drive_id from public.documenti_posizioni p
        where p.documento_id = f.documento_id order by p.id limit 1) as drive_id,
       f.documento_id
from public.fatture f
join public.soggetti s on s.id = f.soggetto_id
join public.documenti d on d.id = f.documento_id;
