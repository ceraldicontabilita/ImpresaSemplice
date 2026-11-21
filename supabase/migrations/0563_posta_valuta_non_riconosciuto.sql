-- 0563: posta_valuta_allegati v3: un file letto ma «Non riconosciuto» (o da classificare) NON è «da elaborare»: resta «da valutare» (da guardare a mano).
-- Solo duplicati e copie di cortesia diventano «da cestinare»; ogni altro tipo riconosciuto è «da elaborare».
create or replace function public.posta_valuta_allegati() returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'solo il server'; end if;
  with letto as (
    select distinct on (a.id) a.id, c.tipo_contenuto
    from public.posta_allegati a
    join public.documenti_posizioni p on p.drive_id = a.drive_id
    join public.censimento_contenuto c on c.documento_id = p.documento_id
    where a.giudizio = 'da_valutare' and a.drive_id is not null and c.tipo_contenuto is not null
    order by a.id, c.censito_il desc nulls last
  )
  update public.posta_allegati a set
    giudizio = case when l.tipo_contenuto ilike 'Duplicato scartato%' or l.tipo_contenuto = 'Copia di cortesia' then 'da_cestinare'
                    when l.tipo_contenuto ilike 'Da eliminare%' or l.tipo_contenuto ilike 'XML non letto' or l.tipo_contenuto ilike 'Non riconosciuto%' or l.tipo_contenuto ilike 'da_classificare%' then 'da_valutare'
                    else 'da_elaborare' end,
    motivo = case when l.tipo_contenuto ilike 'Da eliminare%' then 'senza testo: da guardare come immagine'
                  when l.tipo_contenuto ilike 'XML non letto' then 'XML non letto: da controllare'
                  when l.tipo_contenuto ilike 'Non riconosciuto%' or l.tipo_contenuto ilike 'da_classificare%' then 'contenuto letto ma tipo non riconosciuto: da guardare'
                  else 'contenuto letto: ' || l.tipo_contenuto end
  from letto l where a.id = l.id;
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.posta_valuta_allegati() from public, anon, authenticated;
grant execute on function public.posta_valuta_allegati() to service_role;

update public.posta_allegati set giudizio = 'da_valutare', motivo = 'contenuto letto ma tipo non riconosciuto: da guardare'
where motivo = 'contenuto letto: Non riconosciuto';
