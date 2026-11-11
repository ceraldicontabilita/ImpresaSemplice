-- Il numero del modello segue il nome del file quando c'è (_mod1, _mod2, come nell'elenco dell'Agenzia);
-- altrimenti resta l'ordine di lettura.
create or replace function public.leggi_f24_quietanze() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.esito_lettura = 'conservato' and doc.tipo = 'da_classificare'
             and (doc.motivo is null or doc.motivo not like 'F24 non letto:%')
             and t.testo ~ 'QUIETANZA DI VERSAMENTO' and t.testo ~ 'PROTOCOLLO TELEMATICO'
  loop
    esito := public.carica_f24_quietanza(d);
    if esito like 'letto:%' then n := n + 1; end if;
  end loop;

  -- riallinea i numeri dei modelli ai nomi dei file, solo per i versamenti dove sono diversi
  create temporary table if not exists _mod (id uuid, protocollo text, dal_nome int) on commit drop;
  truncate pg_temp._mod;
  insert into pg_temp._mod
  select f.id, f.protocollo, (substring(doc.nome_file from '_mod(\d+)\.pdf$'))::int
  from public.f24 f join public.documenti doc on doc.id = f.documento_id
  where doc.nome_file ~ '_mod\d+\.pdf$';
  update public.f24 f set modello = f.modello + 1000
  where f.protocollo in (select m.protocollo from pg_temp._mod m join public.f24 x on x.id = m.id where x.modello <> m.dal_nome)
    -- solo se tutti i modelli di quel versamento hanno il numero nel nome
    and not exists (select 1 from public.f24 y where y.protocollo = f.protocollo and y.id not in (select id from pg_temp._mod));
  update public.f24 f set modello = m.dal_nome from pg_temp._mod m where m.id = f.id and f.modello >= 1000;
  return n;
end $$;
revoke execute on function public.leggi_f24_quietanze() from public, anon, authenticated;
