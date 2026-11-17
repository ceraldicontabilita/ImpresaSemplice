-- 0267: colonna «sottotipo» sui documenti, riempita leggendo il contenuto (documenti_testo), 17/11/2026.
-- Prima: 7.314 documenti avevano motivo «conservato con testo e riferimenti: tipo da riconoscere» (categoria già data dal contenuto
-- con classifica_testo, ma nessun tipo preciso). Ora ogni lettore (banca, riscossione, tributi locali, verbali, dichiarazioni)
-- scrive il sottotipo letto nel testo e, se lo riconosce, il motivo diventa «tipo riconosciuto dal contenuto: <sottotipo>».
-- Il tipo («da_classificare») e la categoria non cambiano: restano come li usano le viste e lo spostamento su Drive.
-- Solo aggiunta di colonna e funzione. Nessuna parola di cancellazione.

alter table public.documenti add column if not exists sottotipo text;
comment on column public.documenti.sottotipo is 'Tipo preciso letto dal contenuto del documento (documenti_testo), scritto dai lettori. Mai dal nome del file.';

create or replace function public.imposta_sottotipo(p_documento uuid, p_sottotipo text)
returns void language sql security definer set search_path = '' as $$
  update public.documenti
     set sottotipo = p_sottotipo,
         motivo = case when motivo ilike '%tipo da riconoscere%' then 'tipo riconosciuto dal contenuto: ' || p_sottotipo else motivo end
   where id = p_documento and p_sottotipo is not null;
$$;
revoke all on function public.imposta_sottotipo(uuid, text) from public, anon, authenticated;
