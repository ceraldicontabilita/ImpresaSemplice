-- Il conto 5691 è di Michele Ceraldi (detto dal titolare il 19/11/2026: nella ricevuta l'intestatario non si legge).
-- Sul database: 0409_ricevute_conto_5691_michele_ceraldi.
-- Le sue ricevute vanno nella cartella personale che esiste già: «95 File personali/Michele Ceraldi».
create or replace function public.censimento_cartelle_ricevute_personali() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c
     set cartella = x.cartella_giusta, approvato_il = null
  from (
    select b.documento_id,
           '95 File personali/' || case b.conto when '5459' then 'Ceraldi Vincenzo' when '5471' then 'Ceraldi Valerio' when '5691' then 'Michele Ceraldi' end cartella_giusta
    from public.banca_documenti_letti b
    where b.sottotipo = 'ricevuta_bonifico_banco_bpm' and b.conto in ('5459', '5471', '5691')
  ) x
  where x.documento_id = c.documento_id and c.cartella is distinct from x.cartella_giusta;
  get diagnostics n = row_count; return n;
end $function$;

select public.censimento_cartelle_ricevute_personali();
update public.censimento_contenuto c set approvato_il = now()
where c.approvato_il is null and c.cartella = '95 File personali/Michele Ceraldi'
  and c.documento_id in (select b.documento_id from public.banca_documenti_letti b where b.sottotipo = 'ricevuta_bonifico_banco_bpm' and b.conto = '5691');
