-- 0601: descrizioni di riga scritte in base64 (errore visto nella pagina «Da associare», 22/11/2026)
-- Alcune fatture di Dolciaria Acquaviva (410749 del 27/02/2024 e 413672 del 12/03/2024, riga «CROISSANT DORA… DRITTO PISTACCHIO G.95»)
-- hanno nell'XML la descrizione codificata in base64 di un testo UTF-16: il lettore la salvava com'era e il dizionario mostrava
-- «QwBSAE8ASQBTAFMAQQBOAFQA…». Ora il testo si decodifica; il carattere che il fornitore ha scritto male (non leggibile) diventa «?».
-- 1) funzione descrizione_decodificata(testo): se il testo è base64 di UTF-16 lo decodifica, altrimenti lo lascia com'è;
-- 2) il caricamento XML la usa; 3) le due righe e l'articolo del dizionario già salvati sono corretti (l'XML originale resta com'era).
create or replace function public.descrizione_decodificata(p text)
returns text language plpgsql immutable set search_path to 'public' as $$
declare b bytea; n int; i int; code int; out text := ''; zeri int := 0;
begin
  if p is null or p !~ '^[A-Za-z0-9+/]{16,}={0,2}$' or length(p) % 4 <> 0 then return p; end if;
  begin b := decode(p, 'base64'); exception when others then return p; end;
  n := length(b);
  if n < 8 or n % 2 <> 0 then return p; end if;
  for i in 0 .. n / 2 - 1 loop if get_byte(b, 2 * i + 1) = 0 then zeri := zeri + 1; end if; end loop;
  if zeri < (n / 2) * 0.8 then return p; end if;   -- non è testo UTF-16: si lascia com'è
  for i in 0 .. n / 2 - 1 loop
    code := get_byte(b, 2 * i) + 256 * get_byte(b, 2 * i + 1);
    out := out || case when code = 0 or code = 65533 or code between 55296 and 57343 then '?' else chr(code) end;
  end loop;
  return btrim(regexp_replace(out, '\s+', ' ', 'g'));
end $$;

do $$
declare d text;
begin
  d := pg_get_functiondef('public.carica_fattura_xml'::regproc);
  d := replace(d, 'select v_fid, coalesce(public.num(x.nl)::int, x.ord::int), x.des, ', 'select v_fid, coalesce(public.num(x.nl)::int, x.ord::int), public.descrizione_decodificata(x.des), ');
  execute d;
end $$;

update public.fatture_righe set descrizione = public.descrizione_decodificata(descrizione)
 where descrizione ~ '^[A-Za-z0-9+/]{16,}={0,2}$' and public.descrizione_decodificata(descrizione) <> descrizione;

do $$
declare r record; v_nuova text; v_chiave text;
begin
  for r in select id, soggetto_id, descrizione from public.articoli_fornitore where descrizione ~ '^[A-Za-z0-9+/]{16,}={0,2}$' loop
    v_nuova := public.nome_senza_lotto(public.descrizione_decodificata(r.descrizione));
    v_chiave := public.lotti_chiave(public.descrizione_decodificata(r.descrizione));
    if v_nuova is distinct from r.descrizione and v_chiave is not null
       and not exists (select 1 from public.articoli_fornitore x where x.soggetto_id = r.soggetto_id and x.chiave = v_chiave and x.id <> r.id) then
      update public.articoli_fornitore set descrizione = v_nuova, chiave = v_chiave where id = r.id;
    end if;
  end loop;
end $$;
