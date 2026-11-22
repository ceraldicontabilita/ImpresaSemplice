-- 0609: Le liste con copia locale si aggiornano dopo ogni salvataggio (22/11/2026)
-- Problema: Fatture, Corrispettivi, F24, Fatture estere e Cedolini tengono una copia nel browser per 30 giorni
-- e rileggono solo gli ultimi 60 giorni (cedolini: ultimi 2 anni). Una riga più vecchia modificata, annullata
-- o con il file spostato su Drive restava vecchia nella pagina.
-- Soluzione: ogni salvataggio nelle tabelle che compongono queste liste scrive qui la chiave della riga cambiata
-- (una riga per chiave, aggiornata: la tabella non cresce oltre il numero di righe delle liste).
-- La pagina, quando apre la lista, rilegge solo le righe con cambiato_il dopo l'ultima lettura
-- e toglie quelle che non ci sono più.

create table if not exists public.liste_modifiche (
  lista text not null,          -- fatture | corrispettivi | f24 | fatture_estere | cedolini
  chiave text not null,         -- id della riga nella vista *_elenco (fatture_estere: documento_id)
  cambiato_il timestamptz not null default clock_timestamp(),
  primary key (lista, chiave)
);
create index if not exists liste_modifiche_lista_quando on public.liste_modifiche (lista, cambiato_il);
alter table public.liste_modifiche enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'liste_modifiche' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.liste_modifiche for select to authenticated using ((select ammesso()));
  end if;
end $$;
grant select on public.liste_modifiche to authenticated;

create or replace function public.segna_lista(p_lista text, p_chiavi text[])
returns void language sql security definer set search_path = public as $$
  insert into liste_modifiche (lista, chiave, cambiato_il)
  select p_lista, k, clock_timestamp() from (select distinct unnest(p_chiavi) k) x where k is not null
  on conflict (lista, chiave) do update set cambiato_il = excluded.cambiato_il;
$$;
revoke all on function public.segna_lista(text, text[]) from public, anon, authenticated;

create index if not exists f24_documento_idx on public.f24 (documento_id);
create index if not exists cedolini_documento_idx on public.cedolini (documento_id);

-- Righe delle liste che usano un documento (file su Drive, nome del file)
create or replace function public.segna_liste_documento(p_doc uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_doc is null then return; end if;
  perform segna_lista('fatture', array(select id::text from fatture where documento_id = p_doc));
  perform segna_lista('corrispettivi', array(select id::text from corrispettivi where documento_id = p_doc));
  perform segna_lista('f24', array(select id::text from f24 where documento_id = p_doc));
  perform segna_lista('fatture_estere', array(select documento_id::text from fatture_estere where documento_id = p_doc));
  perform segna_lista('cedolini', array(select id::text from cedolini where documento_id = p_doc));
end $$;
revoke all on function public.segna_liste_documento(uuid) from public, anon, authenticated;

create or replace function public.trg_liste_modifiche()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  -- NEW è nullo nelle eliminazioni, OLD negli inserimenti: si segnano entrambe le chiavi
  case tg_table_name
    when 'fatture' then
      perform segna_lista('fatture', array[new.id::text, old.id::text]);
    when 'corrispettivi' then
      perform segna_lista('corrispettivi', array[new.id::text, old.id::text]);
    when 'corrispettivi_iva' then
      perform segna_lista('corrispettivi', array[new.corrispettivo_id::text, old.corrispettivo_id::text]);
    when 'f24' then
      perform segna_lista('f24', array[new.id::text, old.id::text]);
    when 'f24_righe' then
      perform segna_lista('f24', array[new.f24_id::text, old.f24_id::text]);
    when 'cedolini' then
      perform segna_lista('cedolini', array[new.id::text, old.id::text]);
    when 'fatture_estere' then
      perform segna_lista('fatture_estere', array[new.documento_id::text, old.documento_id::text]);
    when 'documenti_posizioni' then
      perform segna_liste_documento(new.documento_id);
      if tg_op <> 'INSERT' and (tg_op = 'DELETE' or old.documento_id is distinct from new.documento_id) then
        perform segna_liste_documento(old.documento_id);
      end if;
    when 'documenti' then
      perform segna_liste_documento(new.id);
    when 'soggetti' then
      perform segna_lista('fatture', array(select id::text from fatture where soggetto_id = new.id));
    when 'avvisi' then
      if coalesce(new.tipo, '') like 'fattura_estera%' or coalesce(old.tipo, '') like 'fattura_estera%' then
        perform segna_lista('fatture_estere', array(select documento_id::text from fatture_estere
          where documento_id in (new.documento_id, old.documento_id)));
      end if;
    when 'movimenti_banca' then
      perform segna_lista('fatture_estere', array(select documento_id::text from fatture_estere where movimento_id = new.id));
    when 'paypal_movimenti' then
      perform segna_lista('fatture_estere', array(select documento_id::text from fatture_estere where paypal_id = new.transaction_id));
    else null;
  end case;
  return null;
end $$;
revoke all on function public.trg_liste_modifiche() from public, anon, authenticated;

-- Tabelle principali: ogni inserimento, modifica o eliminazione
create or replace trigger liste_modifiche after insert or update or delete on public.fatture for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.corrispettivi for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.corrispettivi_iva for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.f24 for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.f24_righe for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.cedolini for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.fatture_estere for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.documenti_posizioni for each row execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after insert or update or delete on public.avvisi for each row execute function public.trg_liste_modifiche();

-- Tabelle collegate: solo quando cambia un campo che le liste mostrano
create or replace trigger liste_modifiche after update of nome_file on public.documenti for each row
  when (old.nome_file is distinct from new.nome_file) execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after update of denominazione, partita_iva, codice_fiscale on public.soggetti for each row
  when (old.denominazione is distinct from new.denominazione or old.partita_iva is distinct from new.partita_iva
        or old.codice_fiscale is distinct from new.codice_fiscale) execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after update of data_contabile, importo on public.movimenti_banca for each row
  when (old.data_contabile is distinct from new.data_contabile or old.importo is distinct from new.importo)
  execute function public.trg_liste_modifiche();
create or replace trigger liste_modifiche after update of data, finanziamento on public.paypal_movimenti for each row
  when (old.data is distinct from new.data or old.finanziamento is distinct from new.finanziamento)
  execute function public.trg_liste_modifiche();
