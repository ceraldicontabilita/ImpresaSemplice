-- 0560: posta a parole chiave (titolare, 21/11/2026: «copri tutte le sezioni del gestionale; gli allegati sono sempre da scaricare, leggere e valutare:
-- da elaborare o da cestinare»). Tre tabelle: posta_regole (le parole), posta_messaggi (oggetto e testo dei messaggi scattati), posta_allegati (ogni allegato
-- con il giudizio). La lettura è la funzione `posta-parole` (IMAP in sola lettura, ricerca Gmail X-GM-RAW). Non tocca `posta-leggi` (mittenti attendibili).
-- Il testo dei messaggi resta nel database: lo vedono solo gli utenti ammessi (ammesso()).
create table if not exists public.posta_regole (
  id bigserial primary key,
  parola text not null,
  area text not null,
  solo_oggetto boolean not null default false, -- parole corte o ambigue: cercate solo nell'oggetto
  attiva boolean not null default true,
  creata_il timestamptz not null default now(),
  unique (parola)
);
create table if not exists public.posta_messaggi (
  message_id text primary key,
  uid text,
  mittente text,
  oggetto text,
  data timestamptz,
  testo text,
  regole text[] not null default '{}',
  aree text[] not null default '{}',
  n_allegati int not null default 0,
  stato text not null default 'da_leggere' check (stato in ('da_leggere','letto','collegato','ignorato')),
  collegato_a text,
  nota text,
  letto_il timestamptz not null default now()
);
create table if not exists public.posta_allegati (
  id bigserial primary key,
  message_id text not null references public.posta_messaggi(message_id),
  nome text not null,
  tipo text,
  dimensione int,
  sha256 text,
  drive_id text,
  giudizio text not null default 'da_valutare' check (giudizio in ('da_valutare','da_elaborare','da_cestinare')),
  motivo text,
  cestinato_il timestamptz,
  creato_il timestamptz not null default now(),
  unique (message_id, nome, sha256)
);
create index if not exists posta_allegati_drive on public.posta_allegati (drive_id);
create index if not exists posta_allegati_giudizio on public.posta_allegati (giudizio);
create index if not exists posta_messaggi_data on public.posta_messaggi (data desc);

alter table public.posta_regole enable row level security;
alter table public.posta_messaggi enable row level security;
alter table public.posta_allegati enable row level security;
create policy lettura_ammessi on public.posta_regole for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.posta_messaggi for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.posta_allegati for select to authenticated using ((select public.ammesso()));
-- il titolare gestisce le parole e lo stato dei messaggi dalla pagina (nessun delete: una parola si spegne con attiva = false)
create policy parole_scrittura on public.posta_regole for insert to authenticated with check ((select public.ammesso()));
create policy parole_modifica on public.posta_regole for update to authenticated using ((select public.ammesso())) with check ((select public.ammesso()));
create policy messaggi_stato on public.posta_messaggi for update to authenticated using ((select public.ammesso())) with check ((select public.ammesso()));
grant select, insert, update on public.posta_regole to authenticated;
grant usage on sequence public.posta_regole_id_seq to authenticated;
grant select, update on public.posta_messaggi to authenticated;
grant select on public.posta_allegati to authenticated;

-- Parole di partenza: tutte le sezioni del gestionale. solo_oggetto = parole corte o troppo comuni.
insert into public.posta_regole (parola, area, solo_oggetto) values
 -- Personale, paghe, HR
 ('tirocinio','Personale',false),('tirocinante','Personale',false),('unilav','Personale',false),('comunicazione obbligatoria','Personale',false),
 ('proroga','Personale',true),('assunzione','Personale',true),('cessazione','Personale',true),('dimissioni','Personale',false),('licenziamento','Personale',false),
 ('convenzione','Personale',true),('progetto formativo','Personale',false),('registro presenze','Personale',false),('infortunio','Personale',false),
 ('malattia','Personale',true),('certificato medico','Personale',false),('busta paga','Personale',false),('cedolino','Personale',false),('tfr','Personale',true),
 ('cu','Personale',true),('770','Personale',true),('libro unico','Personale',false),('lul','Personale',true),('contratto di lavoro','Personale',false),
 ('lettera di assunzione','Personale',false),('ferie','Personale',true),('permesso','Personale',true),('apprendistato','Personale',false),
 -- Fisco e riscossione
 ('cartella esattoriale','Fisco',false),('intimazione','Fisco',false),('avviso bonario','Fisco',false),('accertamento','Fisco',false),('rateizzazione','Fisco',false),
 ('rottamazione','Fisco',false),('ravvedimento','Fisco',false),('cassetto fiscale','Fisco',false),('f24','Fisco',false),('delega','Fisco',true),
 ('sollecito','Fisco',false),('diffida','Fisco',false),('decreto ingiuntivo','Fisco',false),('pignoramento','Fisco',false),
 ('agenzia delle entrate','Fisco',false),('riscossione','Fisco',false),('durc','Fisco',false),('dm10','Fisco',true),('inail','Fisco',false),('inps','Fisco',false),
 ('liquidazione iva','Fisco',false),('lipe','Fisco',true),('dichiarazione','Fisco',true),('comunicazione di irregolarità','Fisco',false),
 ('fatture e corrispettivi','Fisco',false),('scadenza fiscale','Fisco',false),
 -- Contratti e utenze
 ('disdetta','Contratti',false),('rinnovo','Contratti',true),('scadenza','Contratti',true),('polizza','Contratti',false),('assicurazione','Contratti',false),
 ('canone','Contratti',true),('locazione','Contratti',false),('noleggio','Contratti',false),('contratto','Contratti',true),('bolletta','Contratti',false),
 ('fornitura','Contratti',true),('luce','Contratti',true),('gas','Contratti',true),('telefono','Contratti',true),('abbonamento','Contratti',true),
 -- Verbali e tributi locali
 ('verbale','Verbali',false),('contravvenzione','Verbali',false),('preavviso','Verbali',true),('pagopa','Verbali',false),('tari','Verbali',true),('imu','Verbali',true),
 ('cosap','Verbali',true),('multa','Verbali',false),('codice della strada','Verbali',false),('notifica','Verbali',true),
 -- Banca, carte, finanziamenti, incassi
 ('mutuo','Banca',false),('finanziamento','Banca',false),('rata','Banca',true),('fido','Banca',true),('estratto conto','Banca',false),('addebito','Banca',true),
 ('sdd','Banca',true),('bonifico','Banca',true),('nexi','Banca',false),('sumup','Banca',false),('paypal','Banca',false),('pos','Banca',true),('commissioni','Banca',true),
 -- Fornitori, fatture, merce
 ('fattura','Fornitori',true),('nota di credito','Fornitori',false),('ordine','Fornitori',true),('ddt','Fornitori',true),('documento di trasporto','Fornitori',false),
 ('preventivo','Fornitori',false),('listino','Fornitori',false),('reso','Fornitori',true),('contestazione','Fornitori',false),('estratto conto fornitore','Fornitori',false),
 -- Magazzino, HACCP, igiene
 ('haccp','HACCP',false),('asl','HACCP',true),('sanitario','HACCP',true),('derattizzazione','HACCP',false),('disinfestazione','HACCP',false),('analisi','HACCP',true),
 ('autocontrollo','HACCP',false),('allergeni','HACCP',false),('scia','HACCP',true),('sequestro','HACCP',false),
 -- B&B e alloggiati
 ('prenotazione','B&B',true),('booking','B&B',false),('airbnb','B&B',false),('alloggiati','B&B',false),('tassa di soggiorno','B&B',false),('ross1000','B&B',false),
 ('check-in','B&B',true),
 -- Veicoli
 ('bollo auto','Veicoli',false),('revisione','Veicoli',true),('targa','Veicoli',true),('leasing','Veicoli',false),('carta di circolazione','Veicoli',false),
 -- Legale, PEC
 ('pec','Legale',true),('atto giudiziario','Legale',false),('citazione','Legale',false),('ricorso','Legale',false),('avvocato','Legale',false),('tribunale','Legale',false),
 ('camera di commercio','Legale',false),('visura','Legale',false),('bilancio','Legale',true),('assemblea','Legale',true),('verbale di assemblea','Legale',false),
 -- Commercialista e studio
 ('commercialista','Studio',false),('ferrantini','Studio',false),('da.dif','Studio',false),('consulting','Studio',true)
on conflict (parola) do nothing;

-- Impostazioni (modificabili senza toccare il codice).
insert into public.impostazioni (chiave, valore) values
 ('posta_parole_fase', 'storico'),                                              -- storico = tutta la posta; giornaliera = ultimi 3 giorni
 ('posta_parole_esclusioni', '-category:promotions -category:social -category:forums') -- ricerca Gmail: esclude pubblicità e social
on conflict (chiave) do nothing;

-- Vista della pagina «Posta da leggere»: un messaggio per riga con allegati e giudizio.
create or replace view public.posta_da_leggere with (security_invoker = true) as
select m.message_id, m.data, m.mittente, m.oggetto, m.aree, m.regole, m.stato, m.n_allegati, left(m.testo, 600) as anteprima, m.collegato_a, m.nota,
       (select count(*) from public.posta_allegati a where a.message_id = m.message_id and a.giudizio = 'da_elaborare') as allegati_da_elaborare,
       (select count(*) from public.posta_allegati a where a.message_id = m.message_id and a.giudizio = 'da_cestinare') as allegati_da_cestinare,
       (select count(*) from public.posta_allegati a where a.message_id = m.message_id and a.giudizio = 'da_valutare') as allegati_da_valutare
from public.posta_messaggi m;
alter view public.posta_da_leggere set (security_invoker = true);
grant select on public.posta_da_leggere to authenticated;

-- Giudizio sugli allegati dal CONTENUTO letto (regola del titolare 19/11/2026: il tipo si decide solo dal contenuto, mai dal titolo).
-- Il file è in «00 DA LEGGERE»: il lettore dei documenti lo legge e lo scrive in censimento_contenuto. Qui si traduce il tipo letto in giudizio.
--   da_cestinare = copia di cortesia, scansione senza testo, duplicato già scartato, file senza testo utile;
--   da_elaborare = qualunque altro tipo di documento riconosciuto.
--   Finché il contenuto non è letto resta «da_valutare» (mai deciso dal nome).
create or replace function public.posta_valuta_allegati() returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if auth.role() is distinct from 'service_role' then raise exception 'solo il server'; end if;
  with letto as (
    select a.id, c.tipo_contenuto
    from public.posta_allegati a
    join public.censimento_contenuto c on c.drive_id = a.drive_id
    where a.giudizio = 'da_valutare' and a.drive_id is not null and c.tipo_contenuto is not null
  )
  -- «Scansioni senza testo» e «XML non letto» NON si cestinano da soli: una scansione di un verbale o di un avviso può essere importante
  -- (regola: se il testo manca si guarda l'immagine). Restano «da_valutare» con il motivo.
  update public.posta_allegati a set
    giudizio = case when l.tipo_contenuto ilike 'Duplicato scartato%' or l.tipo_contenuto = 'Copia di cortesia' then 'da_cestinare'
                    when l.tipo_contenuto ilike 'Da eliminare%' or l.tipo_contenuto ilike 'XML non letto' then 'da_valutare'
                    else 'da_elaborare' end,
    motivo = case when l.tipo_contenuto ilike 'Da eliminare%' then 'senza testo: da guardare come immagine'
                  when l.tipo_contenuto ilike 'XML non letto' then 'XML non letto: da controllare'
                  else 'contenuto letto: ' || l.tipo_contenuto end
  from letto l where a.id = l.id;
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.posta_valuta_allegati() from public, anon, authenticated;
grant execute on function public.posta_valuta_allegati() to service_role;

comment on table public.posta_regole is 'Parole chiave della posta (0560). solo_oggetto = cercata solo nell''oggetto. Una parola si spegne con attiva = false, non si cancella.';
comment on table public.posta_messaggi is 'Messaggi scattati dalle parole chiave: oggetto e testo (0560). Lettura solo a utenti ammessi.';
comment on table public.posta_allegati is 'Allegati scaricati dai messaggi scattati, con giudizio da_elaborare / da_cestinare dal contenuto letto (0560).';
