-- Mappa precisa per la categoria «F24» (19/11/2026). Sul database: 0391_censimento_cartelle_f24 e 0391b.
-- La cartella si decide dal tipo letto e dalla data di versamento letta, non più «Varie» per tutti.
create or replace view public.censimento_cartelle_f24_proposta with (security_invoker = true) as
with f as (
  select c.documento_id, c.cartella, d.sottotipo, v.cartella_attuale,
         coalesce((select extract(year from min(b.data_versamento))::int from public.f24_barcode_letti b where b.documento_id = d.id),
                  (select extract(year from min(l.data_versamento))::int from public.f24_varie_lette l where l.documento_id = d.id)) anno_versamento
  from public.censimento_contenuto c
  join public.documenti d on d.id = c.documento_id
  join public.censimento_confronto v on v.documento_id = c.documento_id
  where d.categoria = 'F24' and d.esito_lettura = 'conservato' and d.tipo = 'da_classificare'
)
select documento_id, cartella cartella_prima,
  case
    -- persona diversa dalla società: già messi tra i file personali dai lettori, restano lì
    when cartella_attuale like '95 File personali%' then cartella_attuale
    when sottotipo like 'modello F24 con codice a barre (B%' or sottotipo = 'modello F23 (copia dal Cassetto fiscale)' then
      case when anno_versamento is not null then '04 Tributi e contributi/F24/Quietanze/' || anno_versamento
           when cartella_attuale like '04 Tributi e contributi/F24/Quietanze/%' then cartella_attuale
           else '04 Tributi e contributi/Varie' end
    when sottotipo like 'Cassetto fiscale: versamenti F24%' then '04 Tributi e contributi/F24/Elenchi Cassetto fiscale'
    when sottotipo like 'INPS:%' then '04 Tributi e contributi/INPS/Comunicazioni'
    when sottotipo like 'comunicazione di anomalia nel versamento IVA%' then '04 Tributi e contributi/Avvisi bonari e AdE'
    when sottotipo like 'istruzioni del diritto annuale%' then '04 Tributi e contributi/Diritto camerale'
    -- tipo non riconosciuto: se un lettore lo aveva già messo in una cartella degli F24, resta lì
    when sottotipo is null and cartella_attuale like '04 Tributi e contributi/F24/%' then cartella_attuale
    else '04 Tributi e contributi/Varie'
  end cartella_giusta
from f;

-- quando la cartella giusta cambia, l'approvazione si riapre: così lo spostamento viene rivalutato e rimesso in coda
create or replace function public.censimento_cartelle_f24() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set cartella = p.cartella_giusta, approvato_il = null
  from public.censimento_cartelle_f24_proposta p
  where p.documento_id = c.documento_id and p.cartella_giusta is distinct from c.cartella;
  get diagnostics n = row_count; return n;
end $function$;

select cron.schedule('censimento-contenuto', '* * * * *', $$select public.censisci_contenuto(1500), public.censimento_cartelle_f24(), public.censimento_nomi_ricchi(), public.censimento_nomi_cu()$$);
