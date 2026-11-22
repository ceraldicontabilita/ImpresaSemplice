-- 0602: descrizioni scritte con la codifica sbagliata dal fornitore («ForexÂ® (PVC)», «CLICHÃ¨ PER LAMINA»), 22/11/2026
-- Il testo UTF-8 era stato letto come Windows-1252. La funzione lo rimette giusto solo se la conversione riesce (altrimenti lascia com'è):
-- non si indovina nulla. I caratteri rotti che non si possono recuperare («41� CL.100») restano com'erano: non si inventa «°».
create or replace function public.ripara_mojibake(p text)
returns text language plpgsql immutable set search_path to 'public' as $$
declare r text;
begin
  if p is null or p !~ '(Ã.|Â.|â€)' then return p; end if;
  begin
    r := convert_from(convert_to(p, 'WIN1252'), 'UTF8');
  exception when others then
    return p;
  end;
  return r;
end $$;

do $$
declare d text;
begin
  d := pg_get_functiondef('public.carica_fattura_xml'::regproc);
  d := replace(d, 'public.descrizione_decodificata(x.des)', 'public.ripara_mojibake(public.descrizione_decodificata(x.des))');
  execute d;
end $$;

update public.fatture_righe set descrizione = public.ripara_mojibake(descrizione)
 where descrizione ~ '(Ã.|Â.|â€)' and public.ripara_mojibake(descrizione) <> descrizione;

do $$
declare r record; v_nuova text; v_chiave text;
begin
  for r in select id, soggetto_id, descrizione from public.articoli_fornitore where descrizione ~ '(Ã.|Â.|â€)' loop
    v_nuova := public.ripara_mojibake(r.descrizione);
    v_chiave := public.lotti_chiave(v_nuova);
    if v_nuova <> r.descrizione and v_chiave is not null
       and not exists (select 1 from public.articoli_fornitore x where x.soggetto_id = r.soggetto_id and x.chiave = v_chiave and x.id <> r.id) then
      update public.articoli_fornitore set descrizione = v_nuova, chiave = v_chiave where id = r.id;
    end if;
  end loop;
end $$;
