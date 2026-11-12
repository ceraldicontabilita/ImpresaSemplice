-- Coerenza POS giornaliera (regole di pos_corrispettivi_check.py del vecchio gestionale, controllo a due fasi).
-- Per ogni giorno confronta l'elettronico dichiarato nell'XML dei corrispettivi con il POS reale (NUMIA + SumUp,
-- da incassi_pos_giornalieri). Regole:
--  • XML più basso del POS oltre tolleranza (0,50 €) → da verificare: pagamenti carta non coperti dallo scontrino;
--  • XML più alto del POS (oltre il centesimo) → coerente: è la regola del vecchio gestionale, non un errore;
--  • POS senza XML → in attesa dell'XML; l'RT può chiudere due giorni insieme: il POS si lega alla chiusura successiva
--    entro 2 giorni («chiusa_col_giorno_dopo»);
--  • giorno oltre l'ultimo estratto bancario letto → «fonte_bancaria_mancante», mai zero.
-- È una vista: si ricalcola a ogni lettura, nessun dato copiato.

create or replace view public.coerenza_pos_giornaliera with (security_invoker = true) as
with parametri as (
  select
    (select max(data_contabile) from public.movimenti_banca) as banca_fino,
    0.50::numeric as tolleranza
),
xml as (
  select c.data,
         round(sum(c.pagato_elettronico), 2) as xml_elettronico,
         round(sum(c.venduto), 2) as venduto
  from public.corrispettivi c
  group by c.data
),
pos as (
  select i.data,
         round(sum(case when i.circuito = 'NUMIA' then i.importo else 0 end), 2) as numia,
         round(sum(case when i.circuito = 'SUMUP' then i.importo else 0 end), 2) as sumup
  from public.incassi_pos_giornalieri i
  group by i.data
),
giorni as (
  select data from xml
  union
  select data from pos
),
unito as (
  select g.data,
         coalesce(x.xml_elettronico, 0) as xml_elettronico,
         coalesce(x.venduto, 0) as venduto,
         coalesce(p.numia, 0) as numia,
         coalesce(p.sumup, 0) as sumup,
         round(coalesce(p.numia, 0) + coalesce(p.sumup, 0), 2) as pos_totale,
         (g.data <= pa.banca_fino) as banca_letta,
         pa.tolleranza,
         (select min(x2.data) from xml x2
           where x2.data > g.data and x2.data <= g.data + 2 and x2.xml_elettronico > 0) as chiusa_il
  from giorni g
  cross join parametri pa
  left join xml x on x.data = g.data
  left join pos p on p.data = g.data
),
esiti as (
  select u.*,
    round(u.xml_elettronico - u.pos_totale, 2) as differenza,
    case
      when not u.banca_letta then 'fonte_bancaria_mancante'
      when u.xml_elettronico = 0 and u.pos_totale > 0 and u.chiusa_il is not null then 'chiusa_col_giorno_dopo'
      when u.xml_elettronico = 0 and u.pos_totale > 0 then 'pos_senza_xml'
      when u.xml_elettronico > 0 and u.pos_totale = 0 then 'da_verificare'
      when abs(u.xml_elettronico - u.pos_totale) <= 0.05 then 'quadra'
      when u.xml_elettronico - u.pos_totale >= -u.tolleranza then 'coerente_xml_sopra'
      else 'da_verificare'
    end as esito
  from unito u
)
select
  e.data,
  e.xml_elettronico,
  e.venduto,
  e.numia,
  e.sumup,
  e.pos_totale,
  e.differenza,
  e.esito,
  case e.esito
    when 'quadra' then 'XML e POS quadrano al centesimo'
    when 'coerente_xml_sopra' then 'XML più alto del POS entro tolleranza: coerente'
    when 'da_verificare' then case
      when e.xml_elettronico = 0 then 'POS presente ma nessun elettronico nell''XML'
      when e.pos_totale = 0 then 'Elettronico nell''XML senza accrediti POS'
      else 'XML più basso del POS oltre tolleranza: pagamenti carta non coperti dallo scontrino' end
    when 'pos_senza_xml' then 'POS del giorno, XML non ancora arrivato'
    when 'chiusa_col_giorno_dopo' then 'POS coperto dalla chiusura RT del giorno successivo'
    when 'fonte_bancaria_mancante' then 'Estratto bancario non ancora letto per questo giorno'
  end as motivo
from esiti e;

revoke all on public.coerenza_pos_giornaliera from anon;
grant select on public.coerenza_pos_giornaliera to authenticated;
