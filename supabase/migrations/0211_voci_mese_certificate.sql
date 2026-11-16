-- Voci mensili lette riga per riga dai PDF (LUL e cedolini): netto e voci extra (recuperi di acconto, acconti erogati, altre trattenute).
-- Una riga per dipendente, mese e documento di origine.
create table if not exists public.voci_mese_certificate (
  id bigserial primary key,
  codice_fiscale text,
  nominativo text not null,
  anno int not null,
  mese int not null check (mese between 1 and 12),
  netto numeric(12,2),
  recupero_acconto numeric(12,2),
  acconto_erogato numeric(12,2),
  altre_trattenute numeric(12,2),
  documento_fonte text not null,
  documento_nome text,
  tipo_documento text,
  timbro_inail boolean,
  stampa_provvisoria boolean,
  nota text,
  creato_il timestamptz not null default now(),
  unique (codice_fiscale, anno, mese, documento_fonte)
);

alter table public.voci_mese_certificate enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'voci_mese_certificate' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.voci_mese_certificate for select using ((select ammesso()));
  end if;
end $$;
