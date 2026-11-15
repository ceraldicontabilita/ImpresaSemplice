-- Controllo ritenute dei dipendenti: dal 770 si leggono SOLO codice tributo e periodo (mese/anno),
-- non gli importi versati dichiarati. Per ogni codice+periodo si cerca l'F24 della società e la prova:
-- quietanza dell'Agenzia delle Entrate, ricevuta Entratel di addebito, oppure solo la copia della banca.
-- Regola del periodo: erario (1001, 1040, 1012, 1712, 1713...) mese e anno uguali;
-- addizionali 3802/3848/3845/3846 (saldo) l'F24 riporta «00/MM» e l'anno d'imposta (anno del 770 meno 1, o lo stesso);
-- 3847 (acconto comunale) stesso anno. Si usa l'ultima dichiarazione inviata per ogni anno d'imposta.
-- Senza cancellazioni (niente truncate/delete): la tabella si riempie una volta sola.
create table if not exists public.ritenute_770_quietanze (
  anno_imposta int, dichiarazione text, data_invio date, quadro text, tributo text, mese int, anno int,
  f24_trovati int, prova text, date_versamento text, importo_quietanze numeric, f24_ids text, esito text, nota text,
  calcolato_il timestamptz default now());
alter table public.ritenute_770_quietanze enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'ritenute_770_quietanze' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.ritenute_770_quietanze for select to authenticated using ((select public.ammesso())); end if;
end $$;
with ult as (select distinct on (anno_imposta) id, anno_imposta, identificativo, data_invio from public.dichiarazioni_770 order by anno_imposta, data_invio desc, progressivo desc),
r770 as (select distinct u.anno_imposta, u.identificativo, u.data_invio, q.quadro, r.tributo, r.mese, r.anno
  from ult u join public.d770_quadri q on q.dichiarazione_id = u.id join public.d770_righi r on r.quadro_id = q.id
  where q.quadro in ('ST','SV') and r.tributo is not null and r.mese is not null and r.anno is not null),
f as (select f.id, f.data_versamento, rr.codice, rr.debito,
   coalesce(rr.mese, ((regexp_match(rr.riferimento, '(\d\d)\s*/\s*(\d\d)\s+(\d{4})'))[2])::int) mm,
   coalesce(((regexp_match(rr.riferimento, '(\d\d)\s*/\s*(\d\d)\s+(\d{4})'))[3])::int, rr.anno) aa,
   case when f.fonte like 'quietanza%' or exists (select 1 from public.f24_copie c join public.f24 x on x.id = c.f24_id where c.principale_id = f.id and x.fonte like 'quietanza%') then 'quietanza AdE'
        when exists (select 1 from public.f24_ricevute_link l where coalesce(l.f24_principale_id, l.f24_id) = f.id and l.tipo_ricevuta = 'esito addebito banca') then 'ricevuta Entratel (addebito)'
        else 'solo copia di banca' end prova
  from public.f24_unici f join public.f24_righe_uniche rr on rr.f24_id = f.id
  where f.codice_fiscale = '04523831214' and rr.debito > 0),
m as (select r.*, f.id fid, f.data_versamento, f.debito, f.prova
  from r770 r left join f on f.codice = r.tributo and f.mm = r.mese and (
     (r.tributo ~ '^38(02|48|45|46)$' and f.aa in (r.anno - 1, r.anno)) or (r.tributo !~ '^38(02|48|45|46)$' and f.aa = r.anno)))
insert into public.ritenute_770_quietanze(anno_imposta, dichiarazione, data_invio, quadro, tributo, mese, anno, f24_trovati, prova, date_versamento, importo_quietanze, f24_ids, esito)
select anno_imposta, identificativo, data_invio, quadro, tributo, mese, anno, count(fid),
  case when bool_or(prova = 'quietanza AdE') then 'quietanza AdE' when bool_or(prova like 'ricevuta%') then 'ricevuta Entratel (addebito)'
       when bool_or(prova = 'solo copia di banca') then 'solo copia di banca' else 'nessun documento' end,
  string_agg(distinct data_versamento::text, ', '), sum(debito), string_agg(fid::text, ','),
  case when count(fid) = 0 then 'non trovato'
       when bool_or(prova in ('quietanza AdE', 'ricevuta Entratel (addebito)')) then 'confermato da documento AdE'
       else 'pagato solo secondo la banca' end
from m
where not exists (select 1 from public.ritenute_770_quietanze)
group by 1,2,3,4,5,6,7;

-- Correzione dello stesso giorno: ogni anno ha più invii complementari, non sostitutivi.
-- Il primo calcolo (solo l'ultimo invio) è segnato valido = false; il nuovo usa tutti gli invii dell'anno
-- (codice e periodo uniti). Poi, a mano, i codici da 730 (anno d'imposta nell'F24) e i crediti 1655: vedi docs/REGISTRO_RIORDINO.md.
alter table public.ritenute_770_quietanze add column if not exists valido boolean default true;

-- F24 scaricati dal Cassetto fiscale ma letti come «copia per chi versa»: sono prove dell'Agenzia.
create table if not exists public.f24_prova_cassetto as
select distinct coalesce(c.principale_id, f.id) f24_id, f.documento_id,
  substring(t.testo from 'Data: (\d\d/\d\d/\d{4}) - Ore') scaricato_il
from public.f24 f join public.documenti_testo t on t.documento_id = f.documento_id
left join public.f24_copie c on c.f24_id = f.id
where t.testo ~ 'Utente:\s*04523831214' and f.fonte like 'F24 allo sportello%';
alter table public.f24_prova_cassetto enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'f24_prova_cassetto' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.f24_prova_cassetto for select to authenticated using ((select public.ammesso())); end if;
end $$;
