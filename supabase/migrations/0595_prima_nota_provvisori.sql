-- 0595: Prima nota «Provvisori» (voce 6, logiche del vecchio gestionale docs/logiche_vecchio/05 §9.4 e §9.6)
-- 1) decisioni sulle fatture senza prova di pagamento: da decidere, in attesa della banca, dubbio (con storico)
-- 2) conferma «pagata in cassa» con data e motivo (scrive la riga in Prima nota cassa, esito «dichiarato»)
-- 3) modifica di una riga a mano o di una conferma, con motivo obbligatorio e storico campo per campo
-- 4) blocco delle parole bancarie in cassa («va in Banca, non in Cassa»)
-- Il metodo di pagamento viene sempre dall'anagrafica del fornitore (mai dall'XML); la natura di un pagamento non si inventa.

-- 1) decisioni ---------------------------------------------------------------------------------------------
create table if not exists public.provvisori_decisioni (
  id bigint generated always as identity primary key,
  fattura_id uuid not null references public.fatture(id),
  esito text not null check (esito in ('da_decidere', 'attesa_banca', 'dubbio')),
  nota text,
  utente text default coalesce(auth.jwt() ->> 'email', ''),
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text
);
create index if not exists provvisori_decisioni_fattura on public.provvisori_decisioni (fattura_id) where annullato_il is null;
alter table public.provvisori_decisioni enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'provvisori_decisioni' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.provvisori_decisioni for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
grant select on public.provvisori_decisioni to authenticated;

create or replace function public.provvisorio_decidi(p_fattura uuid, p_esito text, p_nota text default null)
returns text language plpgsql security definer set search_path to 'public' as $$
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_esito is null or p_esito not in ('da_decidere', 'attesa_banca', 'dubbio', 'nessuna') then raise exception 'Scelta non valida'; end if;
  if not exists (select 1 from public.fatture where id = p_fattura and verso = 'ricevuta') then raise exception 'Fattura ricevuta non trovata'; end if;
  if p_esito = 'dubbio' and length(trim(coalesce(p_nota, ''))) < 5 then raise exception 'Scrivi in una frase qual è il dubbio'; end if;
  update public.provvisori_decisioni set annullato_il = now(), annullato_motivo = case when p_esito = 'nessuna' then 'decisione tolta' else 'sostituita da una nuova decisione' end
   where fattura_id = p_fattura and annullato_il is null;
  if p_esito = 'nessuna' then return 'tolta'; end if;
  insert into public.provvisori_decisioni (fattura_id, esito, nota) values (p_fattura, p_esito, nullif(trim(coalesce(p_nota, '')), ''));
  return 'registrata';
end $$;

-- elenco dei provvisori: fatture senza prova di pagamento, con il gruppo (senza usare l'XML come prova)
create or replace view public.fatture_provvisori with (security_invoker = true) as
select d.fattura_id, d.numero, d.data, d.soggetto_id, d.denominazione, d.stato, d.metodo, d.dovuto, d.collegato, d.dichiarato, d.resta,
       d.scadenza, d.modalita_nome, d.classe, d.perche,
       x.esito as decisione, x.nota as decisione_nota, x.creato_il as decisione_il, x.utente as decisione_utente,
       case when x.esito = 'dubbio' then 'dubbio'
            when x.esito = 'da_decidere' then 'da_decidere'
            when x.esito = 'attesa_banca' then 'attesa_banca'
            when d.stato = 'cassa_da_verificare' then 'cassa'
            when d.stato = 'banca_da_collegare' then 'attesa_banca'
            when d.stato = 'pagata_in_parte' then 'parziale'
            else 'da_decidere' end as gruppo
  from public.fatture_da_collegare_dettaglio d
  left join lateral (select p.esito, p.nota, p.creato_il, p.utente from public.provvisori_decisioni p
                      where p.fattura_id = d.fattura_id and p.annullato_il is null order by p.id desc limit 1) x on true;
grant select on public.fatture_provvisori to authenticated;

-- 2) conferma «pagata in cassa» ------------------------------------------------------------------------------
create or replace function public.provvisorio_conferma_cassa(p_fattura uuid, p_data date, p_importo numeric, p_motivo text default null)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare
  v_f record; v_resta numeric; v_stato text; v_id bigint;
  v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select f.id, f.data, f.numero into v_f from public.fatture f where f.id = p_fattura and f.verso = 'ricevuta';
  if not found then raise exception 'Fattura ricevuta non trovata'; end if;
  select round(c.dovuto - c.collegato - c.dichiarato, 2), c.stato into v_resta, v_stato from public.fatture_pagamento_controllo c where c.id = p_fattura;
  if v_stato is null or v_stato in ('pagata_in_banca', 'pagata_dichiarata', 'pagata_contanti', 'pagata_carta_personale', 'compensata_nota_credito', 'non_da_pagare') then
    raise exception 'Questa fattura non ha più nulla da pagare o non è da pagare';
  end if;
  if p_importo is null or p_importo <= 0 then raise exception 'Importo non valido'; end if;
  if p_importo > v_resta + 0.005 then raise exception 'L''importo supera quanto resta da pagare (% €)', v_resta; end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > v_oggi then raise exception 'La data deve essere dal 01/01/2026 a oggi'; end if;
  if p_data < v_f.data then raise exception 'Il pagamento non può essere prima della data della fattura'; end if;
  if p_data <> v_oggi and length(trim(coalesce(p_motivo, ''))) < 5 then raise exception 'La data è diversa da oggi: scrivi il motivo'; end if;
  insert into public.prima_nota (registro, data, importo, fattura_id, metodo, esito, nota, fonte, categoria)
  values ('cassa', p_data, -round(p_importo, 2), p_fattura, 'contanti', 'dichiarato',
          'pagata in contanti: conferma del titolare dal Provvisori' || coalesce(' · ' || nullif(trim(p_motivo), ''), ''),
          'conferma dal Provvisori (titolare)', 'Fatture')
  returning id into v_id;
  update public.provvisori_decisioni set annullato_il = now(), annullato_motivo = 'sostituita dalla conferma in cassa' where fattura_id = p_fattura and annullato_il is null;
  return v_id;
end $$;

create or replace function public.provvisorio_annulla_conferma(p_id bigint, p_motivo text)
returns text language plpgsql security definer set search_path to 'public' as $$
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if length(trim(coalesce(p_motivo, ''))) < 5 then raise exception 'Scrivi il motivo dell''annullo'; end if;
  update public.prima_nota set annullato_il = now(), annullato_motivo = trim(p_motivo)
   where id = p_id and fonte = 'conferma dal Provvisori (titolare)' and annullato_il is null;
  if not found then return 'non_annullabile'; end if;
  return 'annullata';
end $$;

-- 3) modifica con motivo e storico ---------------------------------------------------------------------------
create table if not exists public.prima_nota_storico (
  id bigint generated always as identity primary key,
  prima_nota_id bigint not null references public.prima_nota(id),
  campo text not null,
  vecchio text,
  nuovo text,
  motivo text not null,
  utente text default coalesce(auth.jwt() ->> 'email', ''),
  creato_il timestamptz not null default now()
);
create index if not exists prima_nota_storico_riga on public.prima_nota_storico (prima_nota_id);
alter table public.prima_nota_storico enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'prima_nota_storico' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.prima_nota_storico for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
grant select on public.prima_nota_storico to authenticated;

create or replace function public.prima_nota_modifica(p_id bigint, p_data date, p_importo numeric, p_motivo text)
returns text language plpgsql security definer set search_path to 'public' as $$
declare
  r public.prima_nota%rowtype; v_nuovo numeric; v_resta numeric; v_cambi int := 0;
  v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  if length(trim(coalesce(p_motivo, ''))) < 5 then raise exception 'Scrivi il motivo della modifica'; end if;
  select * into r from public.prima_nota where id = p_id;
  if not found then raise exception 'Riga non trovata'; end if;
  if r.annullato_il is not null then raise exception 'Una riga annullata non si modifica'; end if;
  if r.fonte not in ('inserimento manuale del titolare', 'conferma dal Provvisori (titolare)') then
    raise exception 'Questa riga viene da un documento (estratto, rapporto o ricevuta): non si modifica a mano. Se è sbagliata, si corregge il documento.';
  end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > v_oggi then raise exception 'La data deve essere dal 01/01/2026 a oggi'; end if;
  if p_importo is null or p_importo <= 0 or p_importo > 1000000 then raise exception 'Importo non valido'; end if;
  v_nuovo := case when r.importo < 0 then -round(p_importo, 2) else round(p_importo, 2) end;
  if r.fattura_id is not null then
    select round(c.dovuto - c.collegato - c.dichiarato, 2) into v_resta from public.fatture_pagamento_controllo c where c.id = r.fattura_id;
    if p_importo > coalesce(v_resta, 0) + abs(r.importo) + 0.005 then raise exception 'L''importo supera quanto la fattura può ancora pagare'; end if;
    if p_data < (select data from public.fatture where id = r.fattura_id) then raise exception 'Il pagamento non può essere prima della data della fattura'; end if;
  end if;
  if r.data is distinct from p_data then
    insert into public.prima_nota_storico (prima_nota_id, campo, vecchio, nuovo, motivo) values (p_id, 'data', r.data::text, p_data::text, trim(p_motivo)); v_cambi := v_cambi + 1;
  end if;
  if r.importo is distinct from v_nuovo then
    insert into public.prima_nota_storico (prima_nota_id, campo, vecchio, nuovo, motivo) values (p_id, 'importo', r.importo::text, v_nuovo::text, trim(p_motivo)); v_cambi := v_cambi + 1;
  end if;
  if v_cambi = 0 then return 'nessuna_modifica'; end if;
  update public.prima_nota set data = p_data, importo = v_nuovo where id = p_id;
  return 'modificata';
end $$;

-- 4) blocco delle parole bancarie in cassa (stessa funzione di prima, con il controllo in più) -------------------
create or replace function public.prima_nota_inserisci(p_registro text, p_data date, p_verso text, p_importo numeric, p_metodo text, p_categoria text, p_descrizione text)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare
  v_id bigint;
  v_importo numeric;
  v_doppio bigint;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_registro is null or p_registro not in ('cassa','banca','sumup','carta') then
    raise exception 'Registro non valido';
  end if;
  if p_verso is null or p_verso not in ('entrata','uscita') then
    raise exception 'Scegli entrata o uscita';
  end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > current_date then
    raise exception 'La data deve essere dal 01/01/2026 a oggi';
  end if;
  if p_importo is null or p_importo <= 0 or p_importo > 1000000 then
    raise exception 'Importo non valido';
  end if;
  if p_metodo is not null and p_metodo not in ('assegno','bonifico','carta','contanti','sdd') then
    raise exception 'Metodo non valido';
  end if;
  if coalesce(trim(p_categoria), '') = '' then
    raise exception 'Categoria obbligatoria';
  end if;
  if coalesce(trim(p_descrizione), '') = '' then
    raise exception 'Descrizione obbligatoria';
  end if;
  if (coalesce(p_categoria, '') || ' ' || coalesce(p_descrizione, '')) ilike '%corrispettiv%' then
    raise exception 'I corrispettivi non si inseriscono a mano: arrivano dai file XML del registratore telematico (si caricano in Importa o da Drive). A mano si contano due volte.';
  end if;
  if p_registro in ('cassa', 'banca') and (coalesce(p_categoria, '') || ' ' || coalesce(p_descrizione, '')) ilike '%versament%' then
    raise exception 'Il versamento in banca non si inserisce a mano: la Prima nota cassa lo legge dall''estratto della banca. A mano si conta due volte.';
  end if;
  if p_registro = 'cassa' and (coalesce(p_categoria, '') || ' ' || coalesce(p_descrizione, '')) ~* '(bonifico|bonif\.|sepa|\ysdd\y|\yrid\y|addebito diretto|\yinc\.? ?pos|incas\. ?tramite|p\.o\.s|numia|nexi|\yf24\y|delega unica|commissioni bancarie|imposta (di )?bollo)' then
    raise exception 'Questa descrizione parla di banca (bonifico, SEPA, RID, POS, Nexi, F24, commissioni): va in Banca, non in Cassa.';
  end if;
  v_importo := case when p_verso = 'uscita' then -round(p_importo, 2) else round(p_importo, 2) end;
  select id into v_doppio from public.prima_nota
   where registro = p_registro and data = p_data and importo = v_importo and annullato_il is null
     and lower(trim(coalesce(categoria, ''))) = lower(trim(p_categoria)) and lower(trim(coalesce(nota, ''))) = lower(trim(p_descrizione)) limit 1;
  if v_doppio is not null then
    raise exception 'Esiste già una registrazione uguale (numero %): stesso registro, data, importo, categoria e descrizione. Se è un fatto diverso, cambia la descrizione.', v_doppio;
  end if;
  insert into public.prima_nota (registro, data, importo, metodo, esito, nota, fonte, categoria)
  values (p_registro, p_data, v_importo, p_metodo, 'dichiarato', trim(p_descrizione), 'inserimento manuale del titolare', trim(p_categoria))
  returning id into v_id;
  return v_id;
end $$;
