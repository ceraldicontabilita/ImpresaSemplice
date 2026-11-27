do $$ declare n integer; begin
  if exists(select from public.controllo_mattina m join public.fatture_da_collegare_dettaglio d using(fattura_id) where m.residuo<>greatest(d.resta,0)) then raise exception 'Residui discordanti';end if;
  if exists(select from public.controllo_mattina m join public.fatture_da_collegare_dettaglio d using(fattura_id) where d.classe='quote_da_ripartire' and (m.tipo<>d.classe or d.distinta_drive_id is null)) then raise exception 'Documento cumulativo incoerente';end if;
end $$;
