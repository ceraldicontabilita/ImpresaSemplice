-- 0488: le viste del fascicolo paghe leggono TUTTO lo storico, con la colonna nel_perimetro (20/11/2026, cambio regola del titolare).
-- nel_perimetro = vero da dicembre 2022 (regola del 06/11/2026), falso prima: il sito ha un filtro «Solo da dicembre 2022».
-- paghe_cedolini: ora anche i cedolini senza riga in «cedolini» (storici e dicembre 2022): mese, anno e tipo dal riferimento, PDF da cedolini_storici_drive.
-- paghe_pagamenti: toglie il filtro «non storico» e aggiunge nel_perimetro. Le colonne di prima restano uguali. Nessun drop, nessuna cancellazione.
create or replace view public.paghe_cedolini with (security_invoker = true) as
select p.id as partitario_id,
       p.dipendente,
       c.id as cedolino_id,
       coalesce(c.anno, substring(p.riferimento from '([0-9]{4})$')::integer) as anno,
       coalesce(c.mese, substring(p.riferimento from '([0-9]{2})/[0-9]{4}$')::integer) as mese,
       coalesce(c.tipo, regexp_replace(p.riferimento, ' [0-9]{2}/[0-9]{4}$', '')) as tipo_cedolino,
       p.data,
       coalesce(p.importo_firmato, p.importo) as netto,
       coalesce(r.importo, 0::numeric) as recupero_acconto,
       coalesce(p.importo_firmato, p.importo) + coalesce(r.importo, 0::numeric) as dovuto,
       c.documento_id,
       coalesce((select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1), s.file_drive_id) as drive_id,
       p.nota,
       not p.storico as nel_perimetro
from public.partitario_stipendi p
left join public.cedolini c on c.id = p.cedolino_id
left join public.cedolini_storici_drive s on s.id = p.storici_drive_id
left join public.recuperi_acconto_cedolino r on r.dipendente = p.dipendente and r.anno = c.anno and r.mese = c.mese and c.tipo = 'mensile'
where p.tipo = 'cedolino' and not p.escluso;

create or replace view public.paghe_pagamenti with (security_invoker = true) as
select p.id as partitario_id,
       p.dipendente,
       p.data,
       p.importo,
       p.escluso,
       p.motivo_esclusione,
       p.nota,
       p.movimento_id,
       coalesce(r.riferimento, p.riferimento) as riferimento,
       r.causale,
       r.certezza,
       r.fonti,
       m.descrizione as mov_descrizione,
       m.data_contabile as mov_data,
       coalesce((select x.drive_id from public.documenti_posizioni x where x.documento_id = r.documento_id order by x.id limit 1),
                (select x.drive_id from public.estratti e join public.documenti_posizioni x on x.documento_id = e.documento_id where e.id = m.estratto_id order by x.id limit 1)) as prova_drive_id,
       case when r.documento_id is not null then 'ricevuta del bonifico'
            when m.id is not null then 'estratto conto'
            else null end as prova_tipo,
       not p.storico as nel_perimetro
from public.partitario_stipendi p
left join public.pagamenti_riferimenti r on r.partitario_id = p.id
left join public.movimenti_banca m on m.id = p.movimento_id
where p.tipo = 'acconto';
