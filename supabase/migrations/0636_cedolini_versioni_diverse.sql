-- 0636 (23/11/2026): cedolini storici con DUE versioni diverse dello stesso mese (stesso dipendente, netto diverso).
-- Non si sceglie da soli quale è quella giusta: nel portale resta la prima letta, l'altra si segna «da verificare»
-- e si chiede al titolare (promemoria). Nessun file si cancella.
with s as (
  select d.id, substring(d.motivo from 'di ([A-Z0-9]{16})') cf, substring(d.motivo from '(\d{2})/\d{4}')::int mese,
         substring(d.motivo from '\d{2}/(\d{4})')::int anno,
         public.importo_it(substring(t.testo from 'TOTALE NETTO\s*\n[-\d.,]+ [-\d.,]+ ([\d.]+,\d{2})[+]')) netto
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.tipo in ('cedolino_pregresso', 'cedolino') and d.esito_lettura = 'scartato' and d.motivo like 'stesso cedolino mensile %'
)
update public.documenti d
set motivo = format('da verificare: altra versione del cedolino %s/%s di %s (netto %s, nel portale c''è quello con netto %s)',
                    lpad(s.mese::text, 2, '0'), s.anno, s.cf, s.netto, c.netto)
from s join public.cedolini c on c.codice_fiscale = s.cf and c.anno = s.anno and c.mese = s.mese and c.tipo = 'mensile'
where d.id = s.id and s.netto <> c.netto;

-- la sequenza era rimasta indietro rispetto agli id già scritti
select setval('public.promemoria_titolare_id_seq', (select max(id) from public.promemoria_titolare));

insert into public.promemoria_titolare(da_riproporre_il, argomento, dettaglio)
select current_date, 'Cedolini storici: due versioni dello stesso mese',
       format('%s file di cedolini 2019-2022 sono una seconda versione dello stesso mese con un netto diverso (%s mesi, %s dipendenti). '
              'Nel portale del dipendente c''è la prima letta. Quale è quella giusta (per esempio la ristampa)? '
              'Elenco: documenti con motivo «da verificare: altra versione del cedolino».',
              count(*), count(distinct substring(motivo from 'cedolino (\d{2}/\d{4} di [A-Z0-9]{16})')), count(distinct substring(motivo from 'di ([A-Z0-9]{16})')))
from public.documenti where motivo like 'da verificare: altra versione del cedolino%'
having count(*) > 0;
