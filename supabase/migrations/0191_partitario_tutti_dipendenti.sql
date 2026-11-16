-- Partitario stipendi per tutti i dipendenti.
-- Perimetro: Valerio e Vincenzo da dicembre 2022 (gia' inseriti in 0186); tutti gli altri da gennaio 2023.
-- Dare: cedolini, netto stampato (cedolini.netto). Netto zero = cedolino emesso, va nel partitario.
-- Avere: bonifici in favore del dipendente. Associazione SOLO se univoca:
--   nome e cognome completi in causale, oppure cognome univoco tra i dipendenti (es. MOSCATO = Emanuele Moscato).
--   Cognomi con piu' persone (CERALDI) senza nome completo restano fuori: da verificare.
--   Esclusi: commissioni (ADD.SPE), distribuzioni (DISTRIBUZI), «BENEFICIARI VARI» (mai una persona), fornitori.
-- Nessuna riga cancellata; le righe gia' presenti restano.

-- 1) Cedolini da gennaio 2023 (un cedolino per persona, mese e tipo; il piu' recente)
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, cedolino_id, nota)
select distinct on (c.nominativo, c.anno, c.mese, c.tipo)
  c.nominativo,
  (make_date(c.anno, c.mese, 1) + interval '1 month' - interval '1 day')::date,
  'cedolino',
  c.tipo || ' ' || lpad(c.mese::text, 2, '0') || '/' || c.anno,
  c.netto,
  c.id,
  case when c.netto = 0 then 'netto zero: cedolino emesso' end
from public.cedolini c
where c.nominativo is not null
  and c.netto is not null
  and c.netto >= 0  -- netti negativi (restituzioni) non inseribili col vincolo importo >= 0: da decidere
  and c.anno * 100 + c.mese >= 202301
order by c.nominativo, c.anno, c.mese, c.tipo, c.creato_il desc
on conflict (cedolino_id) do nothing;

-- 2) Acconti: bonifici associati in modo univoco a un dipendente
with emp as (
  select distinct c.nominativo n,
    case
      when c.nominativo ~ '^CERALDI' then null
      when c.nominativo like 'DE SIMONE%' then 'DE SIMONE'
      when c.nominativo like 'DI STASIO%' then 'DI STASIO'
      when c.nominativo like 'D''ALMA%' then 'D''ALMA'
      when c.nominativo like 'LUBRANO%' then 'LUBRANO'
      when c.nominativo like 'POSLIGUA%' then 'POSLIGUA'
      else split_part(c.nominativo, ' ', 1)
    end k
  from public.cedolini c where c.nominativo is not null
),
mov as (
  select m.id, upper(m.descrizione) d, m.data_contabile, -m.importo imp
  from public.movimenti_banca m
  where m.importo < 0
    and m.data_contabile >= date '2023-01-01'
    and upper(m.descrizione) ~ 'FAVORE|FAV\.'
    and upper(m.descrizione) not like '%ADD.SPE%'
    and upper(m.descrizione) not like '%DISTRIBUZI%'
    and upper(m.descrizione) not like '%BENEFICIARI VARI%'
),
hit as (
  select mv.id, e.n
  from mov mv join emp e on (
    mv.d like '%' || upper(e.n) || '%'
    or (e.k is not null and mv.d ~ ('(^|[^A-Z])' || upper(e.k) || '([^A-Z]|$)'))
  )
),
cnt as (select id, count(distinct n) nomi from hit group by id),
univoci as (select h.id, h.n from hit h join cnt c on c.id = h.id where c.nomi = 1)
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota)
select u.n, m.data_contabile, 'acconto',
  'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'),
  m.imp, m.id,
  case
    when m.d like '%STIPENDIO%' then 'causale stipendio'
    when m.d like '%NOTPROVIDE%' then 'causale non fornita: verificare'
    when m.imp > 3000 then 'importo alto senza causale: verificare se e stipendio'
    else 'bonifico senza causale: probabile acconto'
  end
from univoci u join mov m on m.id = u.id
on conflict (movimento_id) do nothing;
