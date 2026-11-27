-- 0638 (23/11/2026): «formato A» (Autorizzazione numerazione unitaria): il periodo della tredicesima e della
-- quattordicesima è scritto «13a MENS. 2022» / «14a MENS. 2022» nella riga MESE RETRIBUITO. Si legge prima del mese.
-- La vista cedolini_da_dividere non esclude più i PDF con una parte già fatta (così il lavoro riparte da dove era).
do $$
declare d text;
begin
  d := pg_get_functiondef('public.carica_cedolino(uuid)'::regprocedure);
  if position('MENS\. (\d{4})' in d) = 0 then
    d := replace(d,
      E'  if m is not null then\n    v_n := public.mese_numero(m[1]);',
      E'  m2 := regexp_match(t, ''(1[34])a MENS\\. (\\d{4})'');\n' ||
      E'  if not v_nuovo and m2 is not null then m := array[case when m2[1] = ''13'' then ''TREDICESIMA'' else ''QUATTORDICESIMA'' end, m2[2]]; end if;\n' ||
      E'  if m is not null then\n    v_n := public.mese_numero(m[1]);');
    if position('MENS\. (\d{4})' in d) = 0 then raise exception 'carica_cedolino: punto da cambiare non trovato'; end if;
    execute d;
  end if;
end $$;

create or replace view public.cedolini_da_dividere with (security_invoker = true) as
select d.id as documento_id, p.drive_id, d.nome_file, length(t.testo) as lunghezza
from public.documenti d
join public.documenti_testo t on t.documento_id = d.id
join lateral (select drive_id from public.documenti_posizioni x where x.documento_id = d.id order by x.drive_id limit 1) p on true
where left(t.testo, 400) ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria'
  and t.testo !~ 'ZUCCHETTI'
  and coalesce(d.esito_lettura, '') <> 'scartato'
  and coalesce(d.motivo, '') not like 'diviso in %'
  and coalesce(d.motivo, '') not like 'non diviso:%'
  and not exists (select 1 from public.cedolini c where c.documento_id = d.id)
  and (select count(distinct x[1]) from regexp_matches(t.testo, '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])', 'g') x) > 1;

-- i due cedolini «14a MENS.» rimasti con «mese non letto»
select public.carica_cedolino(d.id) from public.documenti d join public.documenti_testo t on t.documento_id = d.id
where d.motivo like 'da verificare: busta paga di giugno 2022%' and not exists (select 1 from public.cedolini c where c.documento_id = d.id);
