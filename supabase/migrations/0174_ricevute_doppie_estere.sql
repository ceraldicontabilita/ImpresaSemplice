-- Fatture estere (Anthropic, OpenAI, Replit): ogni ricevuta ha la fattura con lo stesso numero. Decisione del titolare 15/11/2026:
-- le ricevute doppie si tolgono. Non si cancella niente: vanno in «Copia di cortesia» (cartella 99 Copie da eliminare/Fatture di cortesia).
-- Le fatture restano tutte in «Fatture estere». Ogni cambio è registrato in categorie_correzioni.
with x as (select d.id, d.categoria, regexp_replace(t.testo, '\s+', ' ', 'g') s
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where t.testo ~* 'anthropic|openai|replit' and t.testo ~* '^\s*Page 1 of \d+ (Receipt|Invoice)'),
y as (select id, categoria, (s ~* '^Page 1 of \d+ Receipt') ric,
  replace(substring(s from '(?i)Invoice number ([A-Z0-9 -]{8,16}?) (?:Receipt number|Date)'), ' ', '') num from x),
k as (select num from y where num is not null group by num having bool_or(ric) and bool_or(not ric)),
nuova as (select y.id, y.categoria da, case when y.ric then 'Copia di cortesia' else 'Fatture estere' end a
  from y join k using (num) where y.categoria is distinct from case when y.ric then 'Copia di cortesia' else 'Fatture estere' end),
ins as (insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select id, da, a, case when a = 'Copia di cortesia' then 'ricevuta doppia: esiste la fattura con lo stesso numero (decisione titolare 15/11/2026)' else 'fattura estera (ricevuta e fattura dello stesso numero)' end from nuova returning documento_id)
update public.documenti d set categoria = n.a from nuova n where n.id = d.id;
