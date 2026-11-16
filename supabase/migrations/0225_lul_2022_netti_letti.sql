-- 0225: netti dei «Libro unico del lavoro» 2022 (formato vecchio, voce «NETTO BUSTA») letti dal testo dei PDF già nel database.
-- Il netto è l'importo con ,00 che segue l'arrotondamento (es. «0,97 1.160,00 R GIORNO DI RIPOSO»). netto null = layout diverso, da leggere a mano.
-- Copie identiche dello stesso mese e dipendente sono raggruppate (colonna copie). Solo create e insert.
create table if not exists public.lul_vecchi_netti (
  id serial primary key,
  documento_id uuid not null references public.documenti(id),
  anno integer not null,
  mese integer not null,
  dipendente text not null,
  netto numeric(12,2),
  copie integer not null,
  pagine integer,
  fonte text not null default 'Libro unico del lavoro (formato vecchio), testo del PDF'
);
alter table public.lul_vecchi_netti enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'lul_vecchi_netti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.lul_vecchi_netti for select using ((select public.ammesso()));
  end if;
end $$;

insert into public.lul_vecchi_netti (documento_id, anno, mese, dipendente, netto, copie, pagine)
select min(x.id::text)::uuid, x.anno, x.mese, x.nome, x.net, count(*), min(x.pagine)
from (
  select d.id,
    substring(t.testo from '[A-Z]+ (20\d\d) 20 1 5124776507')::int anno,
    array_position(array['GENNAIO','FEBBRAIO','MARZO','APRILE','MAGGIO','GIUGNO','LUGLIO','AGOSTO','SETTEMBRE','OTTOBRE','NOVEMBRE','DICEMBRE'], substring(t.testo from '([A-Z]+) 20\d\d 20 1 5124776507')) mese,
    substring(t.testo from '(?:[A-Z]+ 20\d\d) 20 1 5124776507 \d+ \d+ \d+ ([A-Z'' ]+?) \d\d/\d\d/\d\d') nome,
    replace(replace(substring(regexp_replace(t.testo,'\s+',' ','g') from '\d,\d\d ([\d\.]+,00) (?:[A-Z]{1,3} )?(?:GIORNO|FERIE|ROL|ASPETT|ASSENZ|MALATT|PERM)'), '.', ''), ',', '.')::numeric net,
    t.pagine
  from public.documenti_testo t join public.documenti d on d.id = t.documento_id
  where t.testo like '%5124776507%' and t.testo like '%NETTO BUSTA%'
) x
where x.anno is not null and x.mese is not null and x.nome is not null
  and not exists (select 1 from public.lul_vecchi_netti)
group by x.anno, x.mese, x.nome, x.net;
