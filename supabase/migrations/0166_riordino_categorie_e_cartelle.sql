-- Riordino 15/11/2026: categorie sbagliate e cartelle «Documenti/<categoria>».
-- 1) Registro delle correzioni di categoria (chi, da, a, perché).
create table if not exists public.categorie_correzioni (
  id bigserial primary key,
  documento_id uuid not null references public.documenti(id),
  da text, a text not null, motivo text,
  corretto_il timestamptz default now(),
  unique (documento_id, a));
alter table public.categorie_correzioni enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'categorie_correzioni' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.categorie_correzioni for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

-- 2) Firme sicure sull'intestazione del testo (usate per il controllo, non assegnano da sole).
create or replace function public.firma_documento(s text) returns text language sql immutable set search_path = '' as $$
select case
  when s ~ '<metadatiFattura' then 'Fatture - metadati SdI'
  when s ~* '^\s*(BONIFICO:? RICEVUTA PER ORDINANTE|DATA \d\d/\d\d/\d{4} RIF\. INTERNO MB0B|Bonifico Singolo Mittente)' and s !~* 'satispay|sumup|nexi|numia' then 'Banca - bonifici e contabili'
  when s ~* '^\s*Verbale di (accertamento|contestazione)|Gestione Sanzioni Amministrative' then 'Verbali e sanzioni'
  when s ~* '(R E G I S T R O D E G L I|Registro operazioni (passive|attive))' then 'Contabilità - registri'
  when s ~* '^\s*FATTURA nr\. \S+ del \d\d/\d\d/\d{4} Data ricezione' then 'Copia di cortesia'
  when s ~* 'Documento Unico di Regolarit' then 'INPS - regolarità contributiva'
  when s ~* 'CERTIFICAZIONE UNICA 20\d\d' and s ~* 'DATI ANAGRAFICI' then 'Personale - certificazioni uniche'
  when s ~* 'Ricevuta di (avvenuta )?consegna|Ricevuta di accettazione|POSTA CERTIFICATA' and length(s) < 1200 then 'PEC e comunicazioni'
  when s ~* '(Agenzia delle Entrate[- ]Riscossione|Equitalia).{0,200}(cartella di pagamento|intimazione|preavviso di fermo|pignoramento)' then 'Riscossione e cartelle'
  when s ~* 'comunicazione di irregolarit|art\.? ?36[- ]bis' then 'Avvisi bonari e comunicazioni AdE'
  when s ~* 'Dichiarazione di Assunzione|UNILAV|Modello Unificato Lav' then 'Personale - comunicazioni obbligatorie'
end $$;

-- 3) Le correzioni (righe in categorie_correzioni, scritte il 15/11/2026) si applicano ai documenti.
update public.documenti d set categoria = k.a
from public.categorie_correzioni k
where k.documento_id = d.id and d.categoria is distinct from k.a;

-- 4) Ogni categoria ha una cartella fissa; nessuna cartella nuova «Documenti/<categoria>».
do $$
declare v text := pg_get_viewdef('public.drive_da_spostare'::regclass, true); n text;
begin
  n := replace(v,
    $a$WHEN d.esito_lettura = 'conservato'::text AND d.categoria ~~ 'File personali - %'::text THEN$a$,
    $a$WHEN d.esito_lettura = 'conservato'::text AND d.categoria = 'File personali - altri intestatari'::text THEN '95 File personali'::text
                    WHEN d.esito_lettura = 'conservato'::text AND d.categoria ~~ 'File personali - %'::text THEN$a$);
  n := replace(n,
    $a$ELSE ('Documenti/'::text || d.categoria) || COALESCE('/'::text || d.anno_riferimento::text, ''::text)$a$,
    $a$WHEN 'Fatture - metadati SdI'::text THEN '99 Copie da eliminare/File metadato'::text
                        WHEN 'Assicurazioni'::text THEN '07 Società/Assicurazioni'::text
                        WHEN 'Ordini e preventivi'::text THEN '06 Fornitori/Ordini e preventivi'::text
                        WHEN 'Bolle di consegna'::text THEN '06 Fornitori/Bolle di consegna'::text
                        WHEN 'Atti societari'::text THEN '07 Società/Atti societari'::text
                        WHEN 'TARI'::text THEN '04 Tributi e contributi/TARI'::text
                        WHEN 'Tributi locali - COSAP'::text THEN '04 Tributi e contributi/Varie'::text
                        WHEN 'Tributi locali - IMU'::text THEN '04 Tributi e contributi/Varie'::text
                        WHEN 'INAIL - comunicazioni'::text THEN '04 Tributi e contributi/Varie'::text
                        WHEN 'PayPal - estratti'::text THEN '03 Banca e pagamenti/POS e pagamenti elettronici'::text
                        WHEN 'Bollettini e avvisi di pagamento'::text THEN '03 Banca e pagamenti/PagoPA'::text
                        WHEN 'Banca - comunicazioni'::text THEN '07 Società/PEC e comunicazioni'::text
                        WHEN 'Edilizia e lavori'::text THEN '07 Società/Edilizia e lavori'::text
                        WHEN 'Autorizzazioni e permessi'::text THEN '07 Società/Autorizzazioni e contratti'::text
                        WHEN 'Contratti di locazione'::text THEN '07 Società/Autorizzazioni e contratti'::text
                        WHEN 'Sicurezza e igiene - Covid'::text THEN '08 Laboratorio/HACCP igiene e disinfestazione'::text
                        WHEN 'HACCP - disinfestazione'::text THEN '08 Laboratorio/HACCP igiene e disinfestazione'::text
                        WHEN 'Fondo nuove competenze'::text THEN '05 Personale/Formazione'::text
                        WHEN 'Formazione 4.0'::text THEN '05 Personale/Formazione'::text
                        WHEN 'Tirocini'::text THEN '05 Personale/Tirocini'::text
                        ELSE '90 Da classificare/PDF'::text$a$);
  if n = v or n !~ '90 Da classificare/PDF''::text\s+END' or n ~ 'Documenti/' then
    raise exception 'sostituzione non riuscita';
  end if;
  execute 'create or replace view public.drive_da_spostare as ' || n;
end $$;

-- (create or replace view mantiene i permessi già tolti ad anon e authenticated.)
-- 5) Mappa: le cartelle nuove e le categorie che mancavano.
insert into public.mappa_documenti (tipo_documento, sezione_gestionale, cartella_percorso, per_anno, stato, note) values
 ('Assicurazione (polizza, quietanza, sinistro)', 'Società', '07 Società/Assicurazioni', false, 'attiva', 'riordino 15/11/2026'),
 ('Edilizia e lavori', 'Società', '07 Società/Edilizia e lavori', false, 'attiva', 'riordino 15/11/2026'),
 ('Autorizzazione, permesso, contratto di locazione', 'Società', '07 Società/Autorizzazioni e contratti', false, 'attiva', 'riordino 15/11/2026'),
 ('HACCP igiene e disinfestazione', 'Laboratorio', '08 Laboratorio/HACCP igiene e disinfestazione', false, 'attiva', 'riordino 15/11/2026'),
 ('Formazione del personale', 'Personale', '05 Personale/Formazione', false, 'attiva', 'riordino 15/11/2026')
on conflict do nothing;

-- 6) I documenti corretti rientrano nella coda per essere spostati nella cartella giusta.
update public.drive_pdf p set spostato_il = null, tentativi_spostamento = 0
where p.drive_id in (select pos.drive_id from public.documenti_posizioni pos join public.categorie_correzioni k on k.documento_id = pos.documento_id)
  and p.spostato_il is not null;
