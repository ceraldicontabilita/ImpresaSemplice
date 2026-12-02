-- L'automatismo usa il progressivo dell'XML nel suo anno e sul dispositivo
-- indicato in fattura. La data esplicita dello scontrino consente il passaggio
-- d'anno. Una collisione resta da verificare.
create or replace view public.fatture_emesse_corrispettivo with (security_invoker = true) as
with fatture_emesse as (
  select f.id as fattura_id, f.numero, f.data, f.totale, f.causale, s.denominazione as cliente,
         (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id,
         regexp_replace(f.causale, '[[:space:]]+', ' ', 'g') as testo
  from public.fatture f
  left join public.soggetti s on s.id = f.soggetto_id
  where f.verso = 'emessa' and not coalesce(f.nota_credito, false)
), riferimenti as (
  select f.*, i.scontrino, i.progressivo, i.numero_scontrini,
         g.data_scontrino, g.numero_date, g.data_illeggibile,
         d.matricola, d.numero_matricole
  from fatture_emesse f
  cross join lateral (
    select min(m[1] || '-' || m[2]) as scontrino, min(m[1]::integer) as progressivo,
           count(distinct (m[1], m[2])) as numero_scontrini
    from regexp_matches(f.testo, '\m([0-9]{4})[[:space:]]*-[[:space:]]*([0-9]{3,4})\M', 'g') m
    where f.testo ~* '\m(scontrino|scontino|scontrini|scontini|corrispettiv[oi]|documento commerciale)\M'
  ) i
  cross join lateral (
    select min(dt.giorno) as data_scontrino, count(distinct dt.giorno) as numero_date,
           coalesce(bool_or(dt.giorno is null), false) as data_illeggibile
    from regexp_matches(f.testo,
      '\m(?:del(?: giorno)?|data)[: ]+([0-9]{4}-[0-9]{2}-[0-9]{2}|[0-9]{1,2}(?:[/.-][0-9]{1,2}[/.-](?:[0-9]{4}|[0-9]{2})| [[:alpha:]]+ [0-9]{4}))\M', 'gi') m
    cross join lateral (select public.parse_data_flex(m[1]) as giorno) dt
  ) g
  cross join lateral (
    select min(upper(m[1])) as matricola, count(distinct upper(m[1])) as numero_matricole
    from regexp_matches(f.testo,
      '\m(?:matricola(?: (?:RT|registratore))?|RT)(?: n[.]?)?[: =#-]+([[:alnum:]]{8,25})\M', 'gi') m
  ) d
), abbinamenti as (
  select r.*, rt.quanti as n_rt, rt.corrispetttivo as c_rt, giorno.corrispettivo as c_giorno,
         d.esito as esito_titolare, d.corrispettivo_id as c_titolare, d.nota as nota_titolare
  from riferimenti r
  left join public.fatture_emesse_decisioni d on d.fattura_id = r.fattura_id
  cross join lateral (
    select count(*) as quanti,
           case when count(*) = 1 then (array_agg(c.id))[1] end as corrispetttivo
    from public.corrispettivi c
    where r.numero_scontrini = 1 and r.numero_date <= 1 and not r.data_illeggibile
      and r.numero_matricole <= 1 and c.progressivo = r.progressivo
      and nullif(btrim(c.dispositivo), '') is not null
      and (r.matricola is null or upper(btrim(c.dispositivo)) = r.matricola)
      and c.data <= r.data
      and (
        (r.data_scontrino is not null and c.data = r.data_scontrino)
        or (r.data_scontrino is null and c.data >= make_date(extract(year from r.data)::integer, 1, 1))
      )
  ) rt
  cross join lateral (
    select case when count(*) = 1 then (array_agg(c.id))[1] end as corrispettivo
    from public.corrispettivi c
    where c.data = r.data
  ) giorno
), esiti as (
  select a.*,
         case when a.esito_titolare is not null then a.esito_titolare
              when a.cliente ilike 'ceraldi group%' or a.causale ~* 'omaggi' then 'omaggio'
              when a.c_rt is not null then 'nel_corrispettivo'
              when a.numero_scontrini > 0 then 'da_verificare'
              else 'da_decidere' end as esito_calc
  from abbinamenti a
)
select f.fattura_id, f.numero, f.data as data_fattura, f.cliente, f.totale, f.drive_id,
       case when f.numero_scontrini = 1 then f.scontrino end as scontrino,
       f.esito_calc as esito,
       case when f.esito_titolare is not null then 'dichiarato dal titolare'
            when f.esito_calc = 'omaggio' then 'autofattura per omaggi'
            when f.esito_calc = 'nel_corrispettivo' then 'scontrino scritto nella causale · chiusura RT compatibile'
            when f.numero_scontrini > 1 then 'più scontrini in causale: verificare i rispettivi registratori'
            when f.numero_date > 1 or f.data_illeggibile or f.numero_matricole > 1 then 'data o matricola ambigua nella causale'
            when f.n_rt > 1 then 'più chiusure compatibili: verificare data e matricola'
            when f.esito_calc = 'da_verificare' then 'scontrino in causale, nessuna chiusura compatibile per data e registratore'
            else 'nessuno scontrino nella causale' end as fonte_esito,
       case when f.esito_calc = 'omaggio' then null
            when f.esito_calc = 'nel_corrispettivo' then coalesce(f.c_titolare, f.c_rt)
            when f.esito_calc = 'da_verificare' then null
            else coalesce(f.c_titolare, f.c_giorno) end as corrispettivo_id,
       f.nota_titolare as nota
from esiti f;

update public.fonti_dati
set associazione = 'La fattura con scontrino in causale si collega alla chiusura con progressivo corrispondente e matricola coerente, se indicata. Vale la data dello scontrino quando scritta, altrimenti si cerca nell’anno della fattura. Con più chiusure compatibili o prove discordanti l’abbinamento resta da verificare.',
    aggiornato_il = now()
where chiave = 'fatture_emesse';
