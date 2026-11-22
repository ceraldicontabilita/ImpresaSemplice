-- 0611 · Albero delle relazioni: la regola che dice come sono legati i dati (titolare, 22/11/2026)
-- «si crea albero relazione completo e fai in modo che deve essere costruito così e che non si
--  inventano cose nuove o associazioni in posti sbagliati».
--
-- 1. albero_tabelle: ogni tabella ha un ramo (Fatture, Banca, Personale…) e un ruolo.
-- 2. albero_relazioni: ogni colonna che punta a un'altra tabella è scritta qui, con la sua protezione.
-- 3. 31 chiavi esterne nuove sulle colonne che puntavano ad altre tabelle senza protezione.
-- 4. collegamenti_tipi / collegamenti_ammessi + trigger: in `collegamenti` entrano solo le coppie
--    previste e solo id che esistono davvero.
-- 5. albero_controllo(): elenca tutto ciò che è fuori dall'albero (deve dare 0 errori).
-- 6. Trigger sugli eventi DDL: una tabella nuova, una chiave esterna nuova o una colonna *_id nuova
--    nello schema public vengono rifiutate se prima non sono scritte nell'albero.
-- Nessun drop, delete, truncate o revoke (rieseguibile: tutto «if not exists» / «or replace»).

-- ───────────────────────── 1. tabelle ─────────────────────────
create table if not exists public.albero_tabelle (
  tabella   text primary key,
  ramo      text not null,
  ruolo     text not null default 'dati' check (ruolo in ('dati','anagrafica','legame','regole','copia di prova o storico','sistema')),
  nota      text,
  scritta_il timestamptz not null default now()
);
comment on table public.albero_tabelle is 'Albero delle relazioni (0611): ogni tabella dello schema public con il suo ramo. Una tabella nuova si scrive qui PRIMA di crearla.';

create or replace function public.albero_ramo_di(t text) returns text language sql immutable as $$
  select case
    when t in ('documenti_persone','contratti_modelli','voci_mese_certificate','sedi','periodi_lavoro') then 'Personale'
    when t in ('preventivi_pagamenti','assicurazioni_pagamenti','finanziamenti_soci','ricevute_bonifico_mb','elenco_bonifici_titolare','rimborsi_carte_personali','coerenza_pos_controlli') then 'Banca e pagamenti'
    when t in ('report_fatture_2026','provvisori_decisioni') then 'Fatture'
    when t in ('cassa_riporti','controllo_mattina_giorni') then 'Prima nota e cassa'
    when t in ('avvisi','atti_riscossione','ravvedimenti_proposti','compensazioni_controllo','regole_compensazione','catalogo_tributi','codici_tributo','lipe_periodi','cu_percipienti','pagopa_documenti','ritenute_770_quietanze') then 'Fisco e tributi'
    when t in ('soggetti','anagrafica_fornitori','dizionario_scartate') then 'Fornitori'
    when t in ('scorte_minime','schede_tecniche','smaltimenti','etichette_stampe','conservazione_durate','allergeni','valori_nutrizionali','lavagna_magazzino','ricettario_backup') then 'Magazzino, ricette e laboratorio'
    when t in ('impostazioni','utenti_ammessi','fonti_dati','promemoria_titolare','liste_modifiche','collegamenti','_prova_tdv_prima','censimento_contenuto','mappa_documenti','altri_errori','attese_documentali','regole_riconoscimento','mittenti_attendibili','revisione_classificazioni','p7m_estratti') then case when t in ('impostazioni','utenti_ammessi','fonti_dati','promemoria_titolare','liste_modifiche','collegamenti','_prova_tdv_prima') then 'Sistema' else 'Documenti e Drive' end
    when t like 'albero\_%' then 'Sistema'
    when t like 'documenti%' or t like 'drive\_%' or t like 'cartelle\_%' or t like 'categori%' then 'Documenti e Drive'
    when t like 'posta\_%' then 'Posta'
    when t like 'fornitori\_%' or t like 'articoli\_fornitore%' or t like 'listini\_%' then 'Fornitori'
    when t like 'fatture%' then 'Fatture'
    when t like 'prima\_nota%' then 'Prima nota e cassa'
    when t like 'corrispettivi%' then 'Corrispettivi'
    when t like 'movimenti\_%' or t like 'banca\_%' or t = 'conti' or t like 'estratti%' or t like 'assegni%' or t like 'bonifici\_%'
      or t like 'carte\_%' or t like 'pagamenti\_%' or t like 'paypal\_%' or t like 'sumup\_%' or t like 'satispay\_%'
      or t like 'pos\_%' or t like 'incassi\_pos%' or t like 'mutui\_%' or t like 'reg\_%' then 'Banca e pagamenti'
    when t like 'f24%' or t like 'crediti\_%' or t like 'tributi\_%' or t like 'iva\_%' or t like 'letture\_%' or t like 'cassetto\_%'
      or t like 'inps\_%' or t like 'd770\_%' or t like 'dichiarazioni\_%' or t like 'verbali\_%' or t like 'bilanci%' then 'Fisco e tributi'
    when t = 'dipendenti' or t like 'cedolini%' or t in ('partitario_stipendi','relazione_stipendi','riassegnazioni_pagamenti','recuperi_acconto_cedolino','lul_vecchi_netti','timbrature','missioni','richieste_assenza')
      or t like 'presenze%' or t like 'turni%' or t like 'permessi\_%' or t like 'portale\_%' or t like 'unilav\_%' or t like 'rapporti\_%' or t like 'conciliazioni\_%' then 'Personale'
    when t like 'nomi\_nostri%' or t like 'ricette%' or t like 'produzioni%' or t like 'lotti%' or t like 'magazzino\_%' or t like 'ordini%' or t like 'banco\_%' or t like 'haccp\_%' then 'Magazzino, ricette e laboratorio'
    when t like 'menu\_%' or t like 'prodotti%' then 'Menu e vendita'
    when t like 'bb\_%' then 'B&B'
    when t like 'noleggi\_%' or t like 'import\_noleggi%' or t like 'veicoli\_%' then 'Veicoli e noleggi'
    else 'da assegnare' end $$;

insert into public.albero_tabelle (tabella, ramo, ruolo)
select c.relname, public.albero_ramo_di(c.relname),
  case
    when c.relname in ('_prova_tdv_prima','categoria_prima_20261116','drive_posizione_prima_20261115','ricettario_backup','f24_prova_cassetto')
      or c.relname like '%\_storico' or c.relname like '%\_storia' then 'copia di prova o storico'
    when c.relname in ('soggetti','dipendenti','fornitori_anagrafica','conti','sedi','nomi_nostri','bb_strutture','menu_categorie','menu_sale','haccp_registri','turni_tipi','catalogo_tributi','codici_tributo','presenze_codici') then 'anagrafica'
    when c.relname in ('collegamenti','banca_collegamenti','assegni_fatture','documenti_posizioni','documenti_riferimenti','pagamenti_riferimenti','cedolini_abbinamenti','bonifici_excel_abbinamenti','prodotti_nome_nostro','f24_ricevute_link','fatture_pdf_copie','noleggi_fatture_targa','ricette_archivio_collegamenti') then 'legame'
    when c.relname like '%regole%' or c.relname like 'regole\_%' or c.relname in ('impostazioni','reg_config','f24_tassi_interessi','f24_ravvedimento_fasce') then 'regole'
    when c.relname in ('utenti_ammessi','fonti_dati','promemoria_titolare','liste_modifiche') then 'sistema'
    else 'dati' end
from pg_class c
where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','p')
on conflict (tabella) do nothing;

insert into public.albero_tabelle (tabella, ramo, ruolo, nota) values
  ('albero_tabelle','Sistema','sistema','elenco delle tabelle e del loro ramo'),
  ('albero_relazioni','Sistema','sistema','elenco dei legami tra tabelle'),
  ('collegamenti_tipi','Sistema','regole','tipi usati in collegamenti e la tabella a cui puntano'),
  ('collegamenti_ammessi','Sistema','regole','coppie da_tipo → a_tipo ammesse in collegamenti')
on conflict (tabella) do nothing;

-- ───────────────────────── 3. chiavi esterne nuove ─────────────────────────
-- Dati controllati il 22/11/2026: 0 righe orfane in tutte, tranne categorie_proposte (1): lì la chiave
-- resta «not valid» (protegge le righe nuove, non tocca quella vecchia).
do $$
declare r record;
begin
  for r in select * from (values
    ('assegni','movimento_id','movimenti_banca'),
    ('assicurazioni_pagamenti','movimento_id','movimenti_banca'),
    ('bonifici_excel_abbinamenti','movimento_id','movimenti_banca'),
    ('f24_deleghe_pagamenti','movimento_id','movimenti_banca'),
    ('mutui_pagamenti','movimento_id','movimenti_banca'),
    ('prima_nota','movimento_id','movimenti_banca'),
    ('preventivi_pagamenti','movimento_id','movimenti_banca'),
    ('relazione_stipendi','movimento_id','movimenti_banca'),
    ('verbali_pagamenti','movimento_id','movimenti_banca'),
    ('movimenti_banca_mb','movimento_id','movimenti_banca'),
    ('relazione_stipendi','documento_id','documenti'),
    ('verbali_pagamenti','documento_id','documenti'),
    ('verbali_controllo','documento_id','documenti'),
    ('unilav_letti','documento_id','documenti'),
    ('noleggi_fatture_targa','documento_id','documenti'),
    ('f24_codice_atto','documento_id','documenti'),
    ('ricevute_bonifico_mb','documento_id','documenti'),
    ('revisione_classificazioni','documento_id','documenti'),
    ('f24_ricevute_link','quietanza_documento_id','documenti'),
    ('categorie_proposte','documento_id','documenti'),
    ('preventivi_pagamenti','fattura_id','fatture'),
    ('noleggi_fatture_targa','fattura_id','fatture'),
    ('fatture_pdf_copie','fattura_id','fatture'),
    ('unilav_letti','dipendente_id','dipendenti'),
    ('iva_liquidazioni_versamenti','f24_id','f24'),
    ('f24_deleghe_pagamenti','f24_unico_id','f24'),
    ('cedolini_non_certificati','cedolino_id','cedolini'),
    ('bonifici_excel_abbinamenti','partitario_id','partitario_stipendi'),
    ('partitario_stipendi','storici_drive_id','cedolini_storici_drive'),
    ('unilav_documenti','unilav_id','unilav_letti'),
    ('ravvedimenti_proposti','avviso_id','avvisi'),
    ('articoli_fornitore_unione','canonico_id','articoli_fornitore')
  ) v(t, c, a)
  loop
    if not exists (select 1 from pg_constraint where conname = r.t || '_' || r.c || '_albero_fk') then
      execute format('alter table public.%I add constraint %I foreign key (%I) references public.%I(id) not valid',
                     r.t, r.t || '_' || r.c || '_albero_fk', r.c, r.a);
    end if;
    if r.t <> 'categorie_proposte' then
      execute format('alter table public.%I validate constraint %I', r.t, r.t || '_' || r.c || '_albero_fk');
    end if;
  end loop;
end $$;

-- ───────────────────────── 2. relazioni ─────────────────────────
create table if not exists public.albero_relazioni (
  da_tabella text not null,
  da_colonna text not null,
  a_tabella  text,
  a_colonna  text,
  protezione text not null check (protezione in (
    'chiave esterna',                -- protetta dal database
    'per testo: da sistemare',       -- legame per nome / codice fiscale / partita IVA: va portato a id
    'in collegamenti',               -- legame generico, controllato dal trigger di collegamenti
    'id esterno: non è un legame',   -- id di Drive, PayPal, SumUp, Gmail, richieste…
    'copia di prova o storico')),    -- tabelle di copia: non si collegano
  nota text,
  scritta_il timestamptz not null default now(),
  primary key (da_tabella, da_colonna)
);
comment on table public.albero_relazioni is 'Albero delle relazioni (0611): ogni colonna che punta ad altro. Un legame nuovo si scrive qui PRIMA di crearlo; albero_controllo() segnala ciò che manca.';

-- tutte le chiavi esterne che esistono (comprese le 32 nuove)
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione)
select c.conrelid::regclass::text, a.attname, c.confrelid::regclass::text, af.attname, 'chiave esterna'
from pg_constraint c
join pg_attribute a  on a.attrelid = c.conrelid  and a.attnum  = c.conkey[1]
join pg_attribute af on af.attrelid = c.confrelid and af.attnum = c.confkey[1]
where c.contype = 'f' and c.connamespace = 'public'::regnamespace
on conflict do nothing;

insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota) values
  -- legami per testo (da portare a id: non si aggiungono altri legami di questo tipo)
  ('partitario_stipendi','dipendente','dipendenti','nominativo','per testo: da sistemare','nome scritto a mano'),
  ('pagamenti_riferimenti','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('bonifici_excel_abbinamenti','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('cedolini_storici_drive','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('riassegnazioni_pagamenti','da_dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('riassegnazioni_pagamenti','a_dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('recuperi_acconto_cedolino','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('lul_vecchi_netti','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('prima_nota_excel_mensile','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('prima_nota_excel_pagamenti','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('prima_nota_incollata_buste','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('prima_nota_incollata_pagamenti','dipendente','dipendenti','nominativo','per testo: da sistemare',null),
  ('cedolini','codice_fiscale','dipendenti','codice_fiscale','per testo: da sistemare','codice fiscale'),
  ('cedolini_certificati','codice_fiscale','dipendenti','codice_fiscale','per testo: da sistemare',null),
  ('cedolini_non_certificati','codice_fiscale','dipendenti','codice_fiscale','per testo: da sistemare',null),
  ('voci_mese_certificate','codice_fiscale','dipendenti','codice_fiscale','per testo: da sistemare',null),
  ('conciliazioni_sindacali','codice_fiscale','dipendenti','codice_fiscale','per testo: da sistemare',null),
  ('listini_fornitori','partita_iva','soggetti','partita_iva','per testo: da sistemare',null),
  ('fornitori_metodi_pagamento','partita_iva','soggetti','partita_iva','per testo: da sistemare','metodo di pagamento: la fonte è fornitori_anagrafica'),
  ('fatture_emesse','cessionario_piva','soggetti','partita_iva','per testo: da sistemare',null),
  ('schede_tecniche','fornitore','soggetti','denominazione','per testo: da sistemare',null),
  ('smaltimenti','fornitore','soggetti','denominazione','per testo: da sistemare',null),
  ('preventivi_pagamenti','fornitore','soggetti','denominazione','per testo: da sistemare',null),
  ('fatture_estere','fornitore','soggetti','denominazione','per testo: da sistemare','fornitore estero'),
  -- legame generico
  ('collegamenti','da_id',null,null,'in collegamenti','tabella da collegamenti_tipi'),
  ('collegamenti','a_id',null,null,'in collegamenti','tabella da collegamenti_tipi'),
  -- id esterni
  ('bb_ricariche','paypal_capture_id',null,null,'id esterno: non è un legame','PayPal'),
  ('bb_ricariche','paypal_order_id',null,null,'id esterno: non è un legame','PayPal'),
  ('bb_ricariche','sumup_checkout_id',null,null,'id esterno: non è un legame','SumUp'),
  ('bb_ricariche','movimento_id',null,null,'id esterno: non è un legame','vuota: da decidere se punta a movimenti_banca'),
  ('cartelle_drive','drive_id',null,null,'id esterno: non è un legame','Drive'),
  ('cedolini_storici_drive','file_drive_id',null,null,'id esterno: non è un legame','Drive'),
  ('documenti_posizioni','drive_id',null,null,'id esterno: non è un legame','Drive'),
  ('drive_file','parent_id',null,null,'id esterno: non è un legame','Drive'),
  ('drive_immagini','parent_id',null,null,'id esterno: non è un legame','Drive'),
  ('drive_inventario','parent_id',null,null,'id esterno: non è un legame','Drive'),
  ('drive_pdf','parent_id',null,null,'id esterno: non è un legame','Drive'),
  ('estratti_mensili_generati','drive_id',null,null,'id esterno: non è un legame','Drive'),
  ('paypal_estratti_generati','drive_id',null,null,'id esterno: non è un legame','Drive'),
  ('posta_allegati','drive_id',null,null,'id esterno: non è un legame','Drive'),
  ('paypal_conto','id_paypal',null,null,'id esterno: non è un legame','PayPal'),
  ('paypal_movimenti','finanziamento_id',null,null,'id esterno: non è un legame','PayPal'),
  ('pagamenti_riferimenti','avviso_gmail_id',null,null,'id esterno: non è un legame','Gmail'),
  ('unilav_letti','email_id',null,null,'id esterno: non è un legame','Gmail'),
  ('fatture_estere','id_iva',null,null,'id esterno: non è un legame','partita IVA estera'),
  ('reg_pagamenti','item_id',null,null,'id esterno: non è un legame',null),
  ('haccp_registrazioni','request_id',null,null,'id esterno: non è un legame','id della richiesta (doppio invio)'),
  ('menu_ordini','request_id',null,null,'id esterno: non è un legame','id della richiesta (doppio invio)'),
  ('produzioni','request_id',null,null,'id esterno: non è un legame','id della richiesta (doppio invio)'),
  ('ricette_archivio_collegamenti','archivio_id',null,null,'id esterno: non è un legame','archivio_dolce.json'),
  ('documenti_tipo_letto','regola_id',null,null,'id esterno: non è un legame','vuota'),
  -- copie
  ('drive_posizione_prima_20261115','documento_id',null,null,'copia di prova o storico',null),
  ('drive_posizione_prima_20261115','drive_id',null,null,'copia di prova o storico',null),
  ('f24_prova_cassetto','documento_id',null,null,'copia di prova o storico',null),
  ('f24_prova_cassetto','f24_id',null,null,'copia di prova o storico',null),
  ('ricettario_backup','ricetta_id',null,null,'copia di prova o storico',null),
  ('fornitori_esclusioni_storico','soggetto_id',null,null,'copia di prova o storico',null)
on conflict do nothing;

-- ───────────────────────── 4. collegamenti: solo coppie previste e id veri ─────────────────────────
create table if not exists public.collegamenti_tipi (
  tipo    text primary key,
  tabella text not null,
  colonna text not null default 'id'
);
insert into public.collegamenti_tipi values
  ('documento','documenti','id'),
  ('fattura','fatture','id'),
  ('movimento','movimenti_banca','id'),
  ('prima_nota','prima_nota','id'),
  ('f24','f24','id'),
  ('avviso','avvisi','id'),
  ('ravvedimento','ravvedimenti_proposti','id'),
  ('fascicolo_credito','crediti_fascicoli','codice')
on conflict (tipo) do nothing;

create table if not exists public.collegamenti_ammessi (
  da_tipo text not null references public.collegamenti_tipi(tipo),
  a_tipo  text not null references public.collegamenti_tipi(tipo),
  significato text,
  primary key (da_tipo, a_tipo)
);
insert into public.collegamenti_ammessi values
  ('fattura','documento','file XML o PDF della fattura'),
  ('movimento','documento','ricevuta, commissione, stipendio, preventivo del pagamento'),
  ('movimento','fattura','bonifico del professionista / preventivo pagato'),
  ('prima_nota','fattura','pagamento della fattura'),
  ('prima_nota','movimento','movimento bancario della prima nota'),
  ('prima_nota','documento','prova del pagamento'),
  ('f24','documento','file dell''F24 e fonti del credito'),
  ('f24','f24','copia della stessa delega'),
  ('documento','f24','quietanza e ricevute Entratel'),
  ('documento','documento','pagamento del verbale'),
  ('documento','fattura','copia di cortesia'),
  ('fascicolo_credito','f24','utilizzo del credito in F24'),
  ('fascicolo_credito','documento','documento fonte del credito'),
  ('avviso','ravvedimento','ravvedimento proposto')
on conflict do nothing;

create or replace function public.collegamenti_controlla() returns trigger
language plpgsql security definer set search_path = public as $$
declare t1 record; t2 record; ok boolean;
begin
  if not exists (select 1 from collegamenti_ammessi where da_tipo = new.da_tipo and a_tipo = new.a_tipo) then
    raise exception 'Albero delle relazioni: il collegamento % → % non è previsto (collegamenti_ammessi).', new.da_tipo, new.a_tipo;
  end if;
  select * into t1 from collegamenti_tipi where tipo = new.da_tipo;
  select * into t2 from collegamenti_tipi where tipo = new.a_tipo;
  execute format('select exists (select 1 from public.%I where %I::text = $1)', t1.tabella, t1.colonna) into ok using new.da_id;
  if not ok then raise exception 'Albero delle relazioni: % con id % non esiste in %.', new.da_tipo, new.da_id, t1.tabella; end if;
  execute format('select exists (select 1 from public.%I where %I::text = $1)', t2.tabella, t2.colonna) into ok using new.a_id;
  if not ok then raise exception 'Albero delle relazioni: % con id % non esiste in %.', new.a_tipo, new.a_id, t2.tabella; end if;
  return new;
end $$;

create or replace trigger collegamenti_albero before insert or update of da_tipo, da_id, a_tipo, a_id on public.collegamenti
  for each row execute function public.collegamenti_controlla();

-- ───────────────────────── 5. controllo ─────────────────────────
create or replace function public.albero_controllo()
returns table (gravita text, problema text, tabella text, colonna text, dettaglio text)
language plpgsql stable security definer set search_path = public as $$
declare rr record; n bigint;
begin
  -- tabelle non scritte nell'albero
  return query select 'errore'::text, 'tabella fuori dall''albero'::text, c.relname::text, null::text, 'scriverla in albero_tabelle con il suo ramo'::text
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','p')
      and not exists (select 1 from albero_tabelle t where t.tabella = c.relname);
  return query select 'errore'::text, 'tabella senza ramo'::text, t.tabella, null::text, 'ramo «da assegnare»'::text
    from albero_tabelle t where t.ramo = 'da assegnare';
  -- chiavi esterne non scritte
  return query select 'errore'::text, 'chiave esterna fuori dall''albero'::text, c.conrelid::regclass::text, a.attname::text, 'punta a ' || c.confrelid::regclass::text
    from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    where c.contype = 'f' and c.connamespace = 'public'::regnamespace
      and not exists (select 1 from albero_relazioni r where r.da_tabella = c.conrelid::regclass::text and r.da_colonna = a.attname);
  -- righe dell'albero «chiave esterna» senza chiave vera
  return query select 'errore'::text, 'legame scritto ma non protetto'::text, r.da_tabella, r.da_colonna, 'manca la chiave esterna verso ' || r.a_tabella
    from albero_relazioni r where r.protezione = 'chiave esterna'
      and not exists (select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
                      where c.contype = 'f' and c.conrelid::regclass::text = r.da_tabella and a.attname = r.da_colonna);
  -- colonne *_id / id_* non scritte
  return query select 'errore'::text, 'colonna id fuori dall''albero'::text, col.table_name::text, col.column_name::text, 'scriverla in albero_relazioni'::text
    from information_schema.columns col
    join pg_class k on k.relname = col.table_name and k.relnamespace = 'public'::regnamespace and k.relkind in ('r','p')
    where col.table_schema = 'public' and (col.column_name ~ '_id$' or col.column_name ~ '^id_')
      and not exists (select 1 from albero_relazioni r where r.da_tabella = col.table_name and r.da_colonna = col.column_name)
      and not exists (select 1 from pg_constraint p join pg_attribute a on a.attrelid = p.conrelid and a.attnum = any(p.conkey)
                      where p.contype = 'p' and p.conrelid = k.oid and a.attname = col.column_name and array_length(p.conkey,1) = 1);
  -- collegamenti: coppie non previste
  return query select 'errore'::text, 'collegamento non previsto'::text, 'collegamenti'::text, x.da_tipo || ' → ' || x.a_tipo, count(*)::text || ' righe'
    from collegamenti x where not exists (select 1 from collegamenti_ammessi m where m.da_tipo = x.da_tipo and m.a_tipo = x.a_tipo)
    group by x.da_tipo, x.a_tipo;
  -- collegamenti: id che non esistono
  for rr in select ct.tipo, ct.tabella, ct.colonna from collegamenti_tipi ct loop
    execute format('select count(*) from collegamenti x where (x.da_tipo = $1 and not exists (select 1 from public.%1$I t where t.%2$I::text = x.da_id))
                       or (x.a_tipo = $1 and not exists (select 1 from public.%1$I t where t.%2$I::text = x.a_id))', rr.tabella, rr.colonna)
      into n using rr.tipo;
    if n > 0 then return query select 'dato da sistemare'::text, 'collegamento verso una riga che non esiste'::text, 'collegamenti'::text, rr.tipo, n::text || ' righe'; end if;
  end loop;
  -- chiavi «not valid» con righe orfane
  for rr in select c.conrelid::regclass::text t, a.attname::text col, c.confrelid::regclass::text a_t, af.attname::text a_c
           from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
           join pg_attribute af on af.attrelid = c.confrelid and af.attnum = c.confkey[1]
           where c.contype = 'f' and c.connamespace = 'public'::regnamespace and not c.convalidated loop
    execute format('select count(*) from public.%I x where x.%I is not null and not exists (select 1 from public.%I y where y.%I = x.%I)', rr.t, rr.col, rr.a_t, rr.a_c, rr.col) into n;
    if n > 0 then return query select 'dato da sistemare'::text, 'riga che punta a una riga che non esiste'::text, rr.t, rr.col, n::text || ' righe'; end if;
  end loop;
  -- legami per testo che non trovano la riga
  for rr in select * from albero_relazioni ar where ar.protezione = 'per testo: da sistemare' loop
    execute format('select count(*) from public.%I x where nullif(trim(x.%I::text), '''') is not null and not exists (select 1 from public.%I y where upper(trim(y.%I::text)) = upper(trim(x.%I::text)))',
                   rr.da_tabella, rr.da_colonna, rr.a_tabella, rr.a_colonna, rr.da_colonna) into n;
    if n > 0 then return query select 'dato da sistemare'::text, 'legame per testo che non trova la riga'::text, rr.da_tabella, rr.da_colonna, n::text || ' righe senza ' || rr.a_tabella; end if;
  end loop;
end $$;
comment on function public.albero_controllo() is 'Albero delle relazioni (0611): righe «errore» = struttura fuori dall''albero (deve essere 0); «dato da sistemare» = dati da correggere.';

-- ───────────────────────── 3b. altre 12 chiavi (colonne dentro chiavi primarie composte) ─────────────────────────
-- trovate da albero_controllo(): 0 righe orfane in tutte.
do $$
declare r record;
begin
  for r in select * from (values
    ('assegni_riconciliazioni','movimento_id','movimenti_banca'),
    ('noleggi_pagamenti','movimento_id','movimenti_banca'),
    ('cassetto_versamenti_blocchi','documento_id','documenti'),
    ('cassetto_versamenti_righe','documento_id','documenti'),
    ('cu_percipienti','documento_id','documenti'),
    ('f24_barcode_righe','documento_id','documenti'),
    ('inps_f24_riepilogo_annuo','documento_id','documenti'),
    ('inps_f24_righe','documento_id','documenti'),
    ('mutui_piano','documento_id','documenti'),
    ('sumup_payment_report_righe','documento_id','documenti'),
    ('crediti_f24_fonti','f24_id','f24'),
    ('prima_nota_prove','prima_nota_id','prima_nota')
  ) v(t, c, a)
  loop
    if not exists (select 1 from pg_constraint where conname = r.t || '_' || r.c || '_albero_fk') then
      execute format('alter table public.%I add constraint %I foreign key (%I) references public.%I(id) not valid',
                     r.t, r.t || '_' || r.c || '_albero_fk', r.c, r.a);
      execute format('alter table public.%I validate constraint %I', r.t, r.t || '_' || r.c || '_albero_fk');
    end if;
  end loop;
end $$;

insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione)
select c.conrelid::regclass::text, a.attname, c.confrelid::regclass::text, af.attname, 'chiave esterna'
from pg_constraint c
join pg_attribute a  on a.attrelid = c.conrelid  and a.attnum  = c.conkey[1]
join pg_attribute af on af.attrelid = c.confrelid and af.attnum = c.confkey[1]
where c.contype = 'f' and c.connamespace = 'public'::regnamespace
on conflict do nothing;

-- ───────────────────────── 6. blocco delle strutture nuove fuori dall'albero ─────────────────────────
create or replace function public.albero_blocca_ddl() returns event_trigger
language plpgsql as $$
declare o record; c record;
begin
  for o in select * from pg_event_trigger_ddl_commands()
           where schema_name = 'public' and object_type in ('table','table column','table constraint')
  loop
    if o.object_type = 'table' then
      -- tabella nuova o modificata: deve essere nell'albero
      if not exists (select 1 from public.albero_tabelle t where t.tabella = (select relname from pg_class where oid = o.objid)) then
        raise exception 'Albero delle relazioni: la tabella % non è scritta in albero_tabelle. Scrivila prima (ramo e ruolo), poi creala.', o.object_identity;
      end if;
      -- ogni chiave esterna e ogni colonna *_id della tabella devono essere nell'albero
      for c in select a.attname::text col
               from pg_attribute a where a.attrelid = o.objid and a.attnum > 0 and not a.attisdropped
                 and (a.attname ~ '_id$' or a.attname ~ '^id_')
                 and not exists (select 1 from public.albero_relazioni r where r.da_tabella = (select relname from pg_class where oid = o.objid) and r.da_colonna = a.attname)
                 and not exists (select 1 from pg_constraint p where p.conrelid = o.objid and p.contype = 'p' and p.conkey = array[a.attnum])
      loop
        raise exception 'Albero delle relazioni: la colonna %.% non è scritta in albero_relazioni. Scrivi a quale tabella punta (o che è un id esterno), poi creala.', o.object_identity, c.col;
      end loop;
      for c in select a.attname::text col, p.confrelid::regclass::text a_t
               from pg_constraint p join pg_attribute a on a.attrelid = p.conrelid and a.attnum = p.conkey[1]
               where p.conrelid = o.objid and p.contype = 'f'
                 and not exists (select 1 from public.albero_relazioni r where r.da_tabella = (select relname from pg_class where oid = o.objid) and r.da_colonna = a.attname
                                 and r.protezione = 'chiave esterna' and r.a_tabella = p.confrelid::regclass::text)
      loop
        raise exception 'Albero delle relazioni: il legame %.% → % non è scritto in albero_relazioni come chiave esterna.', o.object_identity, c.col, c.a_t;
      end loop;
    end if;
  end loop;
end $$;

do $$ begin
  if not exists (select 1 from pg_event_trigger where evtname = 'albero_blocca_ddl') then
    create event trigger albero_blocca_ddl on ddl_command_end
      when tag in ('CREATE TABLE','ALTER TABLE','CREATE TABLE AS','SELECT INTO')
      execute function public.albero_blocca_ddl();
  end if;
end $$;

-- ───────────────────────── accesso ─────────────────────────
alter table public.albero_tabelle enable row level security;
alter table public.albero_relazioni enable row level security;
alter table public.collegamenti_tipi enable row level security;
alter table public.collegamenti_ammessi enable row level security;

-- ───────────────────────── 7. elenco leggibile (fonte di docs/ALBERO_RELAZIONI.md) ─────────────────────────
update public.albero_tabelle set ruolo = 'sistema' where tabella in ('albero_tabelle','albero_relazioni');

create or replace view public.albero_elenco as
select at.ramo, at.tabella, at.ruolo,
  (select string_agg(r.da_colonna || ' → ' || coalesce(r.a_tabella,'—') || case when r.protezione = 'chiave esterna' then '' else ' (' || r.protezione || ')' end, '; ' order by r.da_colonna)
     from public.albero_relazioni r where r.da_tabella = at.tabella) as punta_a,
  (select string_agg(distinct r.da_tabella, ', ') from public.albero_relazioni r where r.a_tabella = at.tabella and r.da_tabella <> at.tabella) as puntata_da
from public.albero_tabelle at;
alter view public.albero_elenco set (security_invoker = on);
comment on view public.albero_elenco is 'Albero delle relazioni (0611): ogni tabella con il suo ramo, a cosa punta e chi punta a lei. Fonte di docs/ALBERO_RELAZIONI.md.';
