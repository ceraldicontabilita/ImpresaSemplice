-- 0380 (sul database: 0380a, 0380b, 0380c, 0380d) Censimento dei documenti dal contenuto (titolare, 19/11/2026)
-- Regola: un documento si classifica, si rinomina e si sposta solo per quello che c'è scritto dentro.
-- Il titolo del file non si usa mai. Il nome originale resta in drive_pdf.nome / drive_file.nome.

-- 1) Il classificatore automatico non riceve più il nome del file.
create or replace function public.riconosci_documenti(p_limite integer default 2000)
 returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  with c as (
    select d.id, public.classifica_testo(t.testo, null) cat, t.testo
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.tipo = 'da_classificare' and d.esito_lettura = 'conservato' and d.categoria is null and d.guardato_il is null
    limit p_limite
  ), u as (
    update public.documenti d set categoria = c.cat, anno_riferimento = case when c.cat is not null then public.anno_testo(c.testo, c.cat) end,
      guardato_il = now()
    from c where c.id = d.id
    returning d.categoria
  )
  select count(*) filter (where categoria is not null) into n from u;
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p join public.documenti d on d.id = p.documento_id
  where p.drive_id = f.drive_id and f.spostato_in = 'Conservati da classificare/PDF' and d.categoria is not null and d.categoria <> 'altro';
  return n;
end $function$;

-- 2) Funzioni di servizio per i nomi
create or replace function public.nome_pulito(t text) returns text language sql immutable set search_path to '' as $$
  select left(btrim(regexp_replace(regexp_replace(coalesce(t, ''), '[\\/:*?"<>|\r\n\t]+', ' ', 'g'), '\s+', ' ', 'g')), 150) $$;

create or replace function public.euro_testo(n numeric) returns text language sql immutable set search_path to '' as $$
  select translate(to_char(n, 'FM999,999,990.00'), ',.', '.,') $$;

-- cartella di una categoria: stessa mappa della vista drive_da_spostare
create or replace function public.cartella_di_categoria(c text, anno integer) returns text language sql immutable set search_path to '' as $$
  select case
    when c is null then null
    when c = 'Copia di cortesia' then '99 Copie da eliminare/Fatture di cortesia'
    when c like 'Da eliminare - %' then '99 Copie da eliminare/' || substr(c, 16)
    when c = 'File personali - altri intestatari' then '95 File personali'
    when c like 'File personali - %' then '95 File personali/' || substr(c, 18)
    when c = 'altro' then '90 Da classificare/PDF'
    when c like 'Personale - %' then '05 Personale/' || upper(substr(c, 13, 1)) || substr(c, 14)
    else case c
      when 'Banca - bonifici e contabili' then '03 Banca e pagamenti/Bonifici e contabili'
      when 'Banca - conto anticipi' then '03 Banca e pagamenti/Conto anticipi'
      when 'Banca - liste movimenti' then '03 Banca e pagamenti/Liste movimenti'
      when 'Carte di credito' then '03 Banca e pagamenti/Carte di credito'
      when 'Finanziamenti e mutui' then '03 Banca e pagamenti/Finanziamenti e mutui'
      when 'PagoPA' then '03 Banca e pagamenti/PagoPA'
      when 'POS e pagamenti elettronici' then '03 Banca e pagamenti/POS e pagamenti elettronici'
      when 'Fatture estere' then '01 Fatture/Estere/' || coalesce(anno::text, 'senza anno')
      when 'F24' then '04 Tributi e contributi/Varie'
      when 'F24 - ricevute Entratel' then '04 Tributi e contributi/F24/Ricevute Entratel'
      when 'F24 - elenchi del Cassetto fiscale' then '04 Tributi e contributi/F24/Elenchi Cassetto fiscale'
      when 'INPS DM10' then '04 Tributi e contributi/INPS/DM10/' || coalesce(anno::text, 'senza anno')
      when 'INPS - comunicazioni' then '04 Tributi e contributi/INPS/Comunicazioni'
      when 'INPS - dilazioni' then '04 Tributi e contributi/INPS/Dilazioni'
      when 'INPS - regolarità contributiva' then '04 Tributi e contributi/INPS/Regolarità contributiva'
      when 'Riscossione e cartelle' then '04 Tributi e contributi/Riscossione e cartelle/' || coalesce(anno::text, 'senza anno')
      when 'Verbali e sanzioni' then '04 Tributi e contributi/Verbali e sanzioni'
      when 'Avvisi bonari e comunicazioni AdE' then '04 Tributi e contributi/Avvisi bonari e AdE'
      when 'Dichiarazioni fiscali' then '04 Tributi e contributi/Dichiarazioni/Altre dichiarazioni'
      when 'Fornitori - estratti conto' then '06 Fornitori/Estratti conto'
      when 'Fornitori - solleciti e interessi' then '06 Fornitori/Solleciti e interessi'
      when 'Acquisti online - ricevute' then '06 Fornitori/Acquisti online'
      when 'Camera di Commercio' then '07 Società/Camera di Commercio'
      when 'PEC e comunicazioni' then '07 Società/PEC e comunicazioni'
      when 'Utenze' then '07 Società/Utenze'
      when 'Auto e noleggio' then '07 Società/Auto e noleggio'
      when 'Contabilità - registri' then '07 Società/Contabilità/Registri'
      when 'Contabilità - schede contabili' then '07 Società/Contabilità/Schede contabili'
      when 'HACCP - temperature' then '08 Laboratorio/HACCP temperature'
      when 'Lotti - schede tecniche' then '08 Laboratorio/Schede tecniche Lotti'
      when 'Fatture - copie di cortesia senza XML' then '01 Fatture/Copie di cortesia senza XML'
      when 'Fatture - metadati SdI' then '99 Copie da eliminare/File metadato'
      when 'Assicurazioni' then '07 Società/Assicurazioni'
      when 'Ordini e preventivi' then '06 Fornitori/Ordini e preventivi'
      when 'Bolle di consegna' then '06 Fornitori/Bolle di consegna'
      when 'Atti societari' then '07 Società/Atti societari'
      when 'TARI' then '04 Tributi e contributi/TARI'
      when 'Tributi locali - COSAP' then '04 Tributi e contributi/Varie'
      when 'Tributi locali - IMU' then '04 Tributi e contributi/Varie'
      when 'INAIL - comunicazioni' then '04 Tributi e contributi/Varie'
      when 'PayPal - estratti' then '03 Banca e pagamenti/POS e pagamenti elettronici'
      when 'Bollettini e avvisi di pagamento' then '03 Banca e pagamenti/PagoPA'
      when 'Banca - comunicazioni' then '07 Società/PEC e comunicazioni'
      when 'Edilizia e lavori' then '07 Società/Edilizia e lavori'
      when 'Autorizzazioni e permessi' then '07 Società/Autorizzazioni e contratti'
      when 'Contratti di locazione' then '07 Società/Autorizzazioni e contratti'
      when 'Sicurezza e igiene - Covid' then '08 Laboratorio/HACCP igiene e disinfestazione'
      when 'HACCP - disinfestazione' then '08 Laboratorio/HACCP igiene e disinfestazione'
      when 'Fondo nuove competenze' then '05 Personale/Formazione'
      when 'Formazione 4.0' then '05 Personale/Formazione'
      when 'Tirocini' then '05 Personale/Tirocini'
      else '90 Da classificare/PDF' end
  end $$;

-- 3) Tabella del censimento: una riga per documento, tutto letto dal contenuto
create table if not exists public.censimento_contenuto (
  documento_id uuid primary key references public.documenti(id),
  tipo_contenuto text,          -- che cosa dice il contenuto
  cartella text,                -- dove deve stare
  nome_nuovo text,              -- nome costruito dal contenuto (vuoto = il nome non si tocca)
  data_documento date,
  coerente boolean,             -- il testo conferma la categoria in archivio (vuoto = non valutabile)
  nota text,
  categoria_vista text,         -- categoria al momento del censimento: se cambia, si ricensisce
  censito_il timestamptz not null default now(),
  approvato_il timestamptz      -- solo i censiti approvati vengono rinominati e spostati
);
alter table public.censimento_contenuto enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'censimento_contenuto' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.censimento_contenuto for select using ((select public.ammesso()));
  end if;
end $$;

-- 4) Il censimento: legge le tabelle riempite dai lettori (contenuto) e il testo, mai nome_file
create or replace function public.censisci_contenuto(p_limite integer default 1000)
 returns integer language plpgsql security definer set search_path to '' as $function$
declare
  r record; x record; n integer := 0; v_cf text;
  v_tipo text; v_cart text; v_base text; v_data date; v_coer boolean; v_nota text; v_ct text; v_est text; v_nome text;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  select f.codice_fiscale into v_cf from public.f24 f where f.fonte like 'quietanza%' and f.codice_fiscale is not null
   group by 1 order by count(*) desc limit 1;
  for r in
    select d.id, d.sha256, d.tipo, d.esito_lettura, d.categoria, d.sottotipo, d.anno_riferimento, d.motivo, d.mime, t.testo,
           o.drive_id, coalesce(fp.nome, ff.nome) nome_originale, (ff.drive_id is not null) is_xml
    from public.documenti d
    left join public.documenti_testo t on t.documento_id = d.id
    join lateral (select p.drive_id from public.documenti_posizioni p where p.documento_id = d.id order by p.id limit 1) o on true
    left join public.drive_pdf fp on fp.drive_id = o.drive_id
    left join public.drive_file ff on ff.drive_id = o.drive_id
    left join public.censimento_contenuto c on c.documento_id = d.id
    where d.esito_lettura in ('letto', 'conservato')
      and not (d.tipo = 'da_classificare' and d.categoria is null and d.guardato_il is null)
      and (c.documento_id is null or c.categoria_vista is distinct from d.categoria)
    limit p_limite
  loop
    v_tipo := null; v_cart := null; v_base := null; v_data := null; v_coer := null; v_nota := null;
    -- l'estensione è il formato del file, non un dato: si conserva (serve per .xml.p7m)
    v_est := lower(coalesce(substring(r.nome_originale from '(\.[A-Za-z0-9]{2,5}(\.p7m)?)$'), case when r.mime ilike '%pdf%' then '.pdf' when r.mime ilike '%xml%' then '.xml' else '' end));

    if r.esito_lettura = 'conservato' and r.motivo ~ 'tipo: (metadatiFattura|FileMetadati)\)' then
      v_tipo := 'File metadato SdI'; v_cart := '99 Copie da eliminare/File metadato';
    elsif r.esito_lettura = 'conservato' and (r.categoria = 'Copia di cortesia' or r.categoria like 'Da eliminare - %' or r.categoria like 'File personali - %') then
      v_tipo := r.categoria; v_cart := public.cartella_di_categoria(r.categoria, r.anno_riferimento);
    elsif r.esito_lettura = 'letto' and r.tipo = 'fattura_xml' then
      select f.verso, f.data, f.numero, f.totale, f.nota_credito, s.denominazione, (select count(*) from public.fatture g where g.documento_id = r.id) quante
        into x from public.fatture f left join public.soggetti s on s.id = f.soggetto_id where f.documento_id = r.id order by f.data, f.indice_corpo limit 1;
      if x.data is not null then
        v_tipo := case when x.nota_credito then 'Nota di credito ' else 'Fattura ' end || case when x.verso = 'emessa' then 'emessa' else 'ricevuta' end;
        v_data := x.data;
        v_cart := '01 Fatture/' || case when x.verso = 'emessa' then 'Emesse/' else 'Ricevute/' end || extract(year from x.data)::int;
        v_base := v_tipo || ' ' || x.data || ' n. ' || coalesce(x.numero, '?') || ' - ' || coalesce(x.denominazione, 'soggetto non letto') || ' - ' || coalesce(public.euro_testo(x.totale), '?') || ' EUR'
                  || case when x.quante > 1 then ' (lotto di ' || x.quante || ')' else '' end;
        v_coer := true;
      end if;
    elsif r.esito_lettura = 'letto' and r.tipo = 'corrispettivo_xml' then
      select c.data, c.dispositivo, c.progressivo, c.venduto into x from public.corrispettivi c where c.documento_id = r.id order by c.data limit 1;
      if x.data is not null then
        v_tipo := 'Corrispettivi giornalieri'; v_data := x.data; v_cart := '02 Corrispettivi/' || extract(year from x.data)::int;
        v_base := 'Corrispettivi ' || x.data || ' - cassa ' || coalesce(x.dispositivo, '?') || ' n. ' || coalesce(x.progressivo::text, '?') || ' - venduto ' || coalesce(public.euro_testo(x.venduto), '?') || ' EUR';
        v_coer := true;
      end if;
    elsif r.esito_lettura = 'letto' and r.tipo = 'estratto_conto' then
      select min(e.data_inizio) dal, max(e.data_fine) al, min(co.banca) banca, right(min(co.iban), 4) coda into x
        from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = r.id;
      if x.banca is not null then
        v_tipo := 'Estratto conto bancario'; v_data := x.al; v_cart := '03 Banca e pagamenti/Estratti conto/' || x.banca || ' ' || x.coda;
        v_base := 'Estratto conto ' || x.banca || ' ' || x.coda || ' dal ' || coalesce(x.dal::text, '?') || ' al ' || coalesce(x.al::text, '?');
        v_coer := true;
      end if;
    elsif r.esito_lettura = 'letto' and r.tipo = 'f24' and r.categoria = 'F24 - modelli' then
      select min(m.scadenza) scad, sum(m.saldo) saldo, count(*) quanti, bool_or(m.codice_fiscale = v_cf) azienda into x from public.f24_modelli m where m.documento_id = r.id;
      v_tipo := 'F24 modello (delega da pagare)'; v_data := x.scad;
      v_cart := case when coalesce(x.azienda, false) then '04 Tributi e contributi/F24/Modelli/' else '95 File personali/F24 modelli/' end || coalesce(r.anno_riferimento::text, 'senza anno');
      v_base := 'F24 modello scadenza ' || coalesce(x.scad::text, 'non letta') || ' - saldo ' || coalesce(public.euro_testo(x.saldo), '?') || ' EUR' || case when x.quanti > 1 then ' (' || x.quanti || ' deleghe)' else '' end;
      v_coer := true;
    elsif r.esito_lettura = 'letto' and r.tipo = 'f24' then
      select min(f.data_versamento) data, sum(f.saldo) saldo, count(*) quanti, min(f.protocollo) prot, bool_or(f.codice_fiscale <> v_cf) altri into x from public.f24 f where f.documento_id = r.id;
      if x.data is not null then
        v_tipo := 'F24 quietanza'; v_data := x.data;
        v_cart := case when x.altri then '95 File personali/F24 quietanze/' else '04 Tributi e contributi/F24/Quietanze/' end || extract(year from x.data)::int;
        v_base := 'F24 quietanza ' || x.data || ' - saldo ' || coalesce(public.euro_testo(x.saldo), '?') || ' EUR' || case when x.quanti > 1 then ' (' || x.quanti || ' deleghe)' else coalesce(' - prot. ' || x.prot, '') end;
        v_coer := true;
      end if;
    elsif r.esito_lettura = 'letto' and r.tipo = 'cedolino' then
      select min(c.anno) anno, min(c.mese) filter (where c.anno = (select min(c2.anno) from public.cedolini c2 where c2.documento_id = r.id)) mese,
             count(distinct c.codice_fiscale) persone, min(c.nominativo) nominativo, min(c.formato) formato into x from public.cedolini c where c.documento_id = r.id;
      if x.anno is not null then
        v_tipo := 'Cedolino'; v_data := make_date(x.anno, greatest(least(coalesce(x.mese, 1), 12), 1), 1);
        v_cart := '05 Personale/Cedolini/' || case when x.formato = 'Zucchetti' then 'Formato 1' else 'Formato 2' end || '/' || x.anno;
        v_base := case when x.persone > 1 then 'Cedolini ' else 'Cedolino ' end || x.anno || '-' || lpad(coalesce(x.mese, 0)::text, 2, '0') || ' - ' ||
                  case when x.persone > 1 then x.persone || ' dipendenti' else coalesce(x.nominativo, 'nominativo non letto') end;
        v_coer := true;
      end if;
    elsif r.esito_lettura = 'letto' and r.tipo = 'dichiarazione_770' then
      v_tipo := 'Modello 770'; v_cart := '04 Tributi e contributi/Dichiarazioni/770/' || r.anno_riferimento;
      v_base := 'Modello 770 - anno ' || coalesce(r.anno_riferimento::text, 'non letto'); v_coer := true;
    elsif r.tipo = 'cedolino_pregresso' then
      select count(*) quante, min(s.anno) anno, min(s.mese) mese, min(s.dipendente) dipendente, count(distinct s.dipendente) persone into x
        from public.cedolini_storici_drive s where s.file_drive_id = r.drive_id;
      v_tipo := 'Cedolino storico'; v_cart := '05 Personale/Cedolini paga storici';
      if x.quante = 1 then v_base := 'Cedolino storico ' || x.anno || '-' || lpad(x.mese::text, 2, '0') || ' - ' || x.dipendente; v_coer := true;
      elsif x.quante > 1 then v_base := 'Cedolini storici ' || x.anno || ' - ' || x.quante || ' cedolini di ' || x.persone || ' dipendenti'; v_coer := true;
      end if;
    elsif r.esito_lettura = 'conservato' and r.tipo = 'estratto_conto' then v_tipo := 'Estratto conto che non quadra'; v_cart := '90 Da classificare/Estratti che non quadrano';
    elsif r.esito_lettura = 'conservato' and r.tipo = 'corrispettivo_xml' then v_tipo := 'Corrispettivo non letto'; v_cart := '90 Da classificare/Corrispettivi non letti';
    elsif r.esito_lettura = 'conservato' and r.is_xml then v_tipo := 'XML non letto'; v_cart := '90 Da classificare/XML';
    elsif r.esito_lettura = 'conservato' and r.categoria is not null then
      v_tipo := coalesce(r.sottotipo, r.categoria);
      v_cart := public.cartella_di_categoria(r.categoria, r.anno_riferimento);
      v_ct := public.classifica_testo(r.testo, null);
      if exists (select 1 from public.categorie_correzioni k where k.documento_id = r.id) then
        v_coer := true; v_nota := 'categoria già corretta a mano leggendo il testo';
      elsif r.testo is null or length(r.testo) < 80 then
        v_coer := null; v_nota := 'testo assente o troppo corto: da leggere come immagine';
      elsif v_ct is null then
        v_coer := null; v_nota := 'nessuna regola sul testo conferma la categoria';
      elsif v_ct = r.categoria then v_coer := true;
      else v_coer := false; v_nota := 'il testo fa pensare a: ' || v_ct;
      end if;
      if v_cart not like '9%' and public.titolo_anomalia(r.motivo) is null then
        v_base := r.categoria || case when r.sottotipo is not null and r.sottotipo <> r.categoria then ' - ' || left(r.sottotipo, 60) else '' end;
        select l.ente_emittente, l.numero_atto, l.data_atto, l.importo_totale into x from public.letture_riscossione l where l.documento_id = r.id limit 1;
        if found then v_data := x.data_atto; v_base := v_base || coalesce(' - ' || x.ente_emittente, '') || coalesce(' atto ' || x.numero_atto, '') || coalesce(' del ' || x.data_atto, '') || coalesce(' - ' || public.euro_testo(x.importo_totale) || ' EUR', ''); end if;
        select l.ente_creditore, l.tributo, l.anno, l.importo_totale, l.data_atto into x from public.letture_tributi_locali l where l.documento_id = r.id limit 1;
        if found then v_data := coalesce(v_data, x.data_atto); v_base := v_base || coalesce(' - ' || x.ente_creditore, '') || coalesce(' ' || x.tributo, '') || coalesce(' ' || x.anno, '') || coalesce(' - ' || public.euro_testo(x.importo_totale) || ' EUR', ''); end if;
        select l.data_documento, l.protocollo, l.oggetto into x from public.inps_comunicazioni_lette l where l.documento_id = r.id limit 1;
        if found then v_data := coalesce(v_data, x.data_documento); v_base := v_base || coalesce(' del ' || x.data_documento, '') || coalesce(' - ' || left(x.oggetto, 50), '') || coalesce(' prot. ' || x.protocollo, ''); end if;
        if v_data is null and r.anno_riferimento is not null then v_base := v_base || ' - anno ' || r.anno_riferimento; end if;
      end if;
    else
      v_tipo := 'Non riconosciuto'; v_nota := 'nessun lettore ha riconosciuto il contenuto';
    end if;

    v_nome := case when v_base is not null then public.nome_pulito(v_base) || ' [' || left(r.sha256, 6) || ']' || v_est end;
    insert into public.censimento_contenuto as c (documento_id, tipo_contenuto, cartella, nome_nuovo, data_documento, coerente, nota, categoria_vista, censito_il, approvato_il)
    values (r.id, v_tipo, v_cart, v_nome, v_data, v_coer, v_nota, r.categoria, now(), null)
    on conflict (documento_id) do update set tipo_contenuto = excluded.tipo_contenuto, cartella = excluded.cartella, nome_nuovo = excluded.nome_nuovo,
      data_documento = excluded.data_documento, coerente = excluded.coerente, nota = excluded.nota, categoria_vista = excluded.categoria_vista,
      censito_il = now(), approvato_il = null;
    n := n + 1;
  end loop;
  return n;
end $function$;

-- 5) Confronto tra il censimento e la posizione attuale del file originale
create or replace view public.censimento_confronto with (security_invoker = true) as
select c.documento_id, c.tipo_contenuto, c.cartella, c.nome_nuovo, c.data_documento, c.coerente, c.nota, c.approvato_il,
       o.drive_id, coalesce(fp.spostato_in, ff.spostato_in) cartella_attuale, coalesce(fp.titolo, ff.titolo, fp.nome, ff.nome) nome_attuale,
       coalesce(fp.esito, ff.esito) esito_file,
       case when c.cartella is null then 'senza cartella'
            when coalesce(fp.esito, ff.esito) in ('copia', 'gia_presente') then 'copia: non si tocca'
            when coalesce(fp.spostato_in, ff.spostato_in) is distinct from c.cartella then 'cartella diversa'
            when c.coerente is false then 'il testo non conferma la categoria'
            when c.nome_nuovo is null then 'a posto, nome invariato'
            when coalesce(fp.titolo, ff.titolo, fp.nome, ff.nome) = c.nome_nuovo then 'a posto'
            else 'da rinominare' end stato
from public.censimento_contenuto c
join lateral (select p.drive_id from public.documenti_posizioni p where p.documento_id = c.documento_id order by p.id limit 1) o on true
left join public.drive_pdf fp on fp.drive_id = o.drive_id
left join public.drive_file ff on ff.drive_id = o.drive_id;

-- 6) Approvazione: solo i casi sicuri (cartella uguale a quella attuale, testo che non smentisce la categoria)
create or replace function public.censimento_approva_sicuri() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  -- si approva solo se il contenuto conferma: lettore dedicato, regola sul testo, correzione a mano, o tipo riconosciuto da un lettore del testo
  update public.censimento_contenuto c set approvato_il = now()
  from public.censimento_confronto v
  where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'da rinominare'
    and (c.coerente is true
         or (c.coerente is null and exists (select 1 from public.documenti d where d.id = c.documento_id
                                             and d.sottotipo is not null and d.sottotipo !~* 'illeggibile|da riconoscere|da verificare')));
  get diagnostics n = row_count; return n;
end $function$;

-- 7) La coda degli spostamenti accoglie i censiti approvati (rinomina e, se serve, sposta).
--    La vista esistente viene riscritta partendo dalla sua definizione: i censiti approvati non ricevono più il vecchio titolo.
do $$
declare def text; nuova text;
begin
  def := pg_get_viewdef('public.drive_da_spostare'::regclass, true);
  if def like '%censimento_contenuto%' then return; end if;
  nuova := regexp_replace(def, 'END AS anomalia\s+FROM f', 'END AS anomalia, (EXISTS (SELECT 1 FROM censimento_contenuto cz WHERE cz.documento_id = doc.id AND cz.approvato_il IS NOT NULL)) AS censito FROM f');
  nuova := regexp_replace(nuova, 'CASE\s+WHEN d\.coda = ''pdf''::text AND d\.originale AND NOT', 'CASE WHEN d.censito THEN NULL::text WHEN d.coda = ''pdf''::text AND d.originale AND NOT');
  if nuova = def or nuova not like '%d.censito%' or nuova not like '%AS censito%' then raise exception 'la vista drive_da_spostare è cambiata: riscrittura non applicata'; end if;
  nuova := regexp_replace(nuova, ';\s*$', '');
  execute 'create or replace view public.drive_da_spostare as ' || nuova || $q$
    union all
    select 'pdf'::text, f.drive_id, f.nome, c.documento_id, c.cartella, f.tentativi_spostamento, c.nome_nuovo
    from public.censimento_contenuto c
    join lateral (select p.drive_id from public.documenti_posizioni p where p.documento_id = c.documento_id order by p.id limit 1) o on true
    join public.drive_pdf f on f.drive_id = o.drive_id
    where c.approvato_il is not null and c.cartella is not null and f.stato = 'fatto' and f.spostato_il is not null and f.tentativi_spostamento < 3
      and f.esito not in ('copia', 'gia_presente')
      and (f.spostato_il < c.approvato_il or (c.nome_nuovo is not null and coalesce(f.titolo, f.nome) <> c.nome_nuovo))
    union all
    select 'xml'::text, f.drive_id, f.nome, c.documento_id, c.cartella, f.tentativi_spostamento, c.nome_nuovo
    from public.censimento_contenuto c
    join lateral (select p.drive_id from public.documenti_posizioni p where p.documento_id = c.documento_id order by p.id limit 1) o on true
    join public.drive_file f on f.drive_id = o.drive_id
    where c.approvato_il is not null and c.cartella is not null and f.stato = 'fatto' and f.spostato_il is not null and f.tentativi_spostamento < 3
      and f.esito not in ('copia', 'gia_presente')
      and (f.spostato_il < c.approvato_il or (c.nome_nuovo is not null and coalesce(f.titolo, f.nome) <> c.nome_nuovo))$q$;
end $$;

-- 8) Il censimento gira da solo: prende i documenti nuovi e quelli a cui è cambiata la categoria
select cron.schedule('censimento-contenuto', '* * * * *', $$select public.censisci_contenuto(1500)$$);
select cron.schedule('censimento-approva', '*/5 * * * *', $$select public.censimento_approva_sicuri()$$);

-- 9) Spostamenti sicuri (0380e): si avvia a mano, dopo aver guardato censimento_confronto
create or replace function public.censimento_approva_spostamenti() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  -- spostamenti sicuri: il contenuto conferma il tipo e la cartella giusta è un'altra cartella «vera»
  -- (non le cartelle di attesa 90/95/99, non «Varie», non «senza anno», non la sottocartella della stessa cartella)
  update public.censimento_contenuto c set approvato_il = now()
  from public.censimento_confronto v
  where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and c.coerente is true
    and v.cartella_attuale is not null and v.cartella_attuale not like 'Cestino%'
    and c.cartella not like '9%' and c.cartella <> '04 Tributi e contributi/Varie' and c.cartella not like '%/senza anno'
    and c.cartella not like v.cartella_attuale || '/%' and v.cartella_attuale not like c.cartella || '/%';
  get diagnostics n = row_count; return n;
end $function$;
