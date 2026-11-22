-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114061400): applicata ma non salvata nel repository quando fu eseguita.
alter table public.cedolini add column if not exists tipo text not null default 'mensile';
alter table public.cedolini add constraint cedolini_tipo_check check (tipo in ('mensile','tredicesima','quattordicesima','altro'));
alter table public.cedolini drop constraint cedolini_codice_fiscale_anno_mese_key;
alter table public.cedolini add constraint cedolini_cf_anno_mese_tipo_key unique (codice_fiscale, anno, mese, tipo);
create or replace view public.cedolini_elenco as
 select id, codice_fiscale, nominativo, anno, mese, netto, formato,
  (select p.drive_id from documenti_posizioni p where p.documento_id = c.documento_id order by p.id limit 1) as drive_id,
  tipo
 from public.cedolini c;