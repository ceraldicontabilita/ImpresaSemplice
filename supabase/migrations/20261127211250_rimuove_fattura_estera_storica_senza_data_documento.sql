-- Fatture estere storiche senza data documento, riscontrate da ricezione e anno del fascicolo.
lock table public.fatture_estere in share row exclusive mode;

with bersaglio as (
    select f.documento_id
    from public.fatture_estere f
    join public.documenti d on d.id = f.documento_id
    where f.data is null
      and f.storica is true
      and f.data_ricezione < date '2026-01-01'
      and d.anno_riferimento = extract(year from f.data_ricezione)
), salvate as (
    insert into privato.recupero_contabile_20261127 (tabella, azione, riga)
    select 'fatture_estere', 'rimuovi', to_jsonb(f)
    from public.fatture_estere f
    join bersaglio b on b.documento_id = f.documento_id
    returning (riga->>'documento_id')::uuid as documento_id
)
delete from public.fatture_estere f
using salvate s
where s.documento_id=f.documento_id;
