-- 0322: MOTORE A REGOLE per riconoscere il tipo dei documenti «tipo da riconoscere» (punto 1 del passaggio di consegne). 18/11/2026.
-- Una tabella di regole (categoria, schema del testo, sottotipo, e come leggere data, importo, numero, periodo, extra) e un solo lettore.
-- Per aggiungere un'area basta aggiungere regole (migrazione con inserimenti), senza nuove funzioni.
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Campo non trovato = NULL (non si inventa niente).
-- La prima regola che combacia (per ordine) vince; le regole con categoria «*» valgono per ogni categoria.
-- Per ogni documento riconosciuto chiama public.imposta_sottotipo (motivo -> «tipo riconosciuto dal contenuto: ...»). Tipo e categoria non cambiano.
-- completo = trovati tutti i campi per cui la regola ha uno schema di lettura. Rieseguibile. Nessuna parola di cancellazione.

create or replace function public.parse_data_flex(t text) returns date language plpgsql immutable set search_path = '' as $$
declare m text[];
  mesi_it text[] := array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
  mesi_en text[] := array['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
begin
  if t is null then return null; end if;
  m := regexp_match(t, '(\d{4})-(\d{2})-(\d{2})');
  if m is not null then return make_date(m[1]::int, m[2]::int, m[3]::int); end if;
  m := regexp_match(t, '(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})');
  if m is not null then return make_date(m[3]::int, m[2]::int, m[1]::int); end if;
  m := regexp_match(lower(t), '(\d{1,2}) (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre) (\d{4})');
  if m is not null then return make_date(m[3]::int, array_position(mesi_it, m[2]), m[1]::int); end if;
  m := regexp_match(lower(t), '(\d{1,2}) (jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]* (\d{4})');
  if m is not null then return make_date(m[3]::int, array_position(mesi_en, m[2]), m[1]::int); end if;
  return null;
exception when others then return null;
end $$;

create or replace function public.parse_importo_flex(t text) returns numeric language plpgsql immutable set search_path = '' as $$
declare x text;
begin
  if t is null then return null; end if;
  x := regexp_replace(t, '[^0-9.,\-]', '', 'g');
  if x = '' then return null; end if;
  if x ~ '^-?\d{1,3}(\.\d{3})*(,\d+)?$' then return replace(replace(x, '.', ''), ',', '.')::numeric; end if;
  if x ~ '^-?\d{1,3}(,\d{3})*(\.\d+)?$' then return replace(x, ',', '')::numeric; end if;
  if x ~ '^-?\d+,\d+$' then return replace(x, ',', '.')::numeric; end if;
  if x ~ '^-?\d+(\.\d+)?$' then return x::numeric; end if;
  return null;
exception when others then return null;
end $$;

create table if not exists public.regole_riconoscimento (
  id serial primary key,
  categoria text not null,
  ordine integer not null default 100,
  pattern text not null,
  sottotipo text not null,
  data_re text, importo_re text, numero_re text, periodo_re text, extra_re text,
  nota text,
  creata_il timestamptz default now()
);
comment on table public.regole_riconoscimento is 'Regole del motore di riconoscimento del tipo dei documenti: pattern = espressione sul testo con gli spazi ridotti a uno; data_re, importo_re, numero_re, periodo_re, extra_re = espressioni con un gruppo da leggere (vuote = campo non previsto). Vince la prima regola per ordine. Usate da riconosci_varie() e leggi_varie().';
alter table public.regole_riconoscimento enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'regole_riconoscimento' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.regole_riconoscimento for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create table if not exists public.documenti_tipo_letto (
  documento_id uuid primary key,
  regola_id integer,
  sottotipo text,
  data_documento date,
  importo numeric,
  numero text,
  periodo text,
  extra text,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.documenti_tipo_letto is 'Tipo e dati principali dei documenti riconosciuti dal motore a regole (regole_riconoscimento), letti dal CONTENUTO. Una riga per documento. Scritta da leggi_varie().';
alter table public.documenti_tipo_letto enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'documenti_tipo_letto' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.documenti_tipo_letto for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.riconosci_varie(p_categoria text, p_testo text) returns jsonb language plpgsql stable set search_path = '' as $$
declare s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g'); r record;
  v_data date; v_imp numeric; v_num text; v_per text; v_ext text; v_ok boolean;
begin
  if s = '' then return null; end if;
  for r in select * from public.regole_riconoscimento where categoria in (p_categoria, '*') order by ordine, id loop
    if s ~ r.pattern then
      v_data := case when r.data_re is not null then public.parse_data_flex(substring(s from r.data_re)) end;
      v_imp := case when r.importo_re is not null then public.parse_importo_flex(substring(s from r.importo_re)) end;
      v_num := case when r.numero_re is not null then substring(s from r.numero_re) end;
      v_per := case when r.periodo_re is not null then substring(s from r.periodo_re) end;
      v_ext := case when r.extra_re is not null then substring(s from r.extra_re) end;
      v_ok := (r.data_re is null or v_data is not null) and (r.importo_re is null or v_imp is not null)
          and (r.numero_re is null or v_num is not null) and (r.periodo_re is null or v_per is not null);
      return jsonb_build_object('regola', r.id, 'sottotipo', r.sottotipo, 'data', v_data, 'importo', v_imp, 'numero', v_num, 'periodo', v_per, 'extra', v_ext, 'completo', v_ok);
    end if;
  end loop;
  return null;
end $$;

-- prova a secco (non scrive): quanti documenti per tipo, e quanti completi
create or replace function public.prova_varie(p_categoria text default null)
returns table(categoria text, sottotipo text, n bigint, completi bigint)
language sql stable set search_path = '' as $$
  select d.categoria, coalesce(j->>'sottotipo', '(non riconosciuto)'), count(*), count(*) filter (where (j->>'completo')::boolean)
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    cross join lateral (select public.riconosci_varie(d.categoria, t.testo) j) q
   where d.motivo ilike '%tipo da riconoscere%' and (p_categoria is null or d.categoria = p_categoria)
   group by 1, 2 order by 1, 3 desc
$$;

create or replace function public.leggi_varie(p_categoria text default null)
returns table(categoria text, letti bigint, riconosciuti bigint, completi bigint)
language plpgsql set search_path = '' as $$
declare r record; j jsonb; ids uuid[] := '{}'; ric uuid[] := '{}'; comp uuid[] := '{}';
begin
  for r in
    select d.id, d.categoria, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.motivo ilike '%tipo da riconoscere%' and (p_categoria is null or d.categoria = p_categoria)
  loop
    ids := ids || r.id;
    j := public.riconosci_varie(r.categoria, r.testo);
    if j is null then continue; end if;
    ric := ric || r.id;
    if (j->>'completo')::boolean then comp := comp || r.id; end if;
    insert into public.documenti_tipo_letto (documento_id, regola_id, sottotipo, data_documento, importo, numero, periodo, extra, completo)
    values (r.id, (j->>'regola')::int, j->>'sottotipo', (j->>'data')::date, (j->>'importo')::numeric, j->>'numero', j->>'periodo', j->>'extra', (j->>'completo')::boolean)
    on conflict (documento_id) do update set regola_id = excluded.regola_id, sottotipo = excluded.sottotipo, data_documento = excluded.data_documento,
      importo = excluded.importo, numero = excluded.numero, periodo = excluded.periodo, extra = excluded.extra, completo = excluded.completo, letto_il = now();
    perform public.imposta_sottotipo(r.id, j->>'sottotipo');
  end loop;
  return query
    select d.categoria, count(*), count(*) filter (where d.id = any(ric)), count(*) filter (where d.id = any(comp))
      from public.documenti d where d.id = any(ids) group by d.categoria order by 2 desc;
end $$;

-- ---------- regole: F24 - ricevute Entratel ----------
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, numero_re, extra_re)
select v.* from (values
 ('F24 - ricevute Entratel', 10, $r$^Esito versamento unificato - F24 Il pagamento telematico con protocollo \d+ prog\. \d+ del \d{2}/\d{2}/\d{4} .*DA CONSIDERARE NON EFFETTUATO$r$,
   'esito F24: addebito non riuscito (pagamento NON effettuato)', $r$ del (\d{2}/\d{2}/\d{4}) $r$, $r$protocollo (\d+) prog$r$, $r$ABI (\d{5})$r$),
 ('F24 - ricevute Entratel', 20, $r$^Esito versamento unificato - F24 Il pagamento telematico con protocollo$r$,
   'esito F24: pagamento inoltrato alla banca', $r$ del (\d{2}/\d{2}/\d{4}) $r$, $r$protocollo (\d+) prog$r$, $r$ABI (\d{5})$r$),
 ('F24 - ricevute Entratel', 30, $r$^Esito versamento unificato - F24 Pagamento telem\. con protoc\.$r$,
   'esito F24: quietanza disponibile nel Cassetto fiscale', $r$ del (\d{2}/\d{2}/\d{4}) $r$, $r$protoc\. (\d+) prog$r$, null),
 ('F24 - ricevute Entratel', 40, $r$^Esito versamento unificato - F24 La richiesta di pagamento telem$r$,
   'esito F24: richiesta di pagamento non accolta', $r$ Li, (\d{2}/\d{2}/\d{4})$r$, $r$protocollo (\d+)$r$, null),
 ('F24 - ricevute Entratel', 50, $r$^Versamento unificato - F24 In data \d{2}/\d{2}/\d{4} alle ore$r$,
   'ricevuta F24 di acquisizione del file (Entratel)', $r$^Versamento unificato - F24 In data (\d{2}/\d{2}/\d{4})$r$, $r$numero di protocollo (\d+) al$r$, $r$richiesta di n\. (\d+) pagamenti$r$),
 ('F24 - ricevute Entratel', 60, $r$^Ti trovi in: Conferma ricezione Il sistema ha ricevuto il file$r$,
   'Entratel: conferma di ricezione del file', $r$(\d{2}/\d{2}/\d{4})$r$, null, null),
 ('F24 - ricevute Entratel', 70, $r$^Annullamento altri documenti .*scartata$r$,
   'ricevuta di scarto di una richiesta di annullamento', $r$ Li, (\d{2}/\d{2}/\d{4})$r$, $r$Protocollo: (\d+) prog$r$, null),
 ('F24 - ricevute Entratel', 80, $r$^Annullamento altri documenti$r$,
   'ricevuta di annullamento di un pagamento', $r$In data (\d{2}/\d{2}/\d{4}) alle ore$r$, $r$Protocollo telematico: (\d+) prog$r$, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, numero_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);

-- ---------- regole: Finanziamenti e mutui ----------
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, extra_re)
select v.* from (values
 ('Finanziamenti e mutui', 10, $r$^Filiale \S+ Finanziamento n\. \d+/\d+ Data \d{2}/\d{2}/\d{4}$r$,
   'mutuo: avviso di addebito della rata', $r$Data (\d{2}/\d{2}/\d{4})$r$, $r$tramite EUR ([0-9.,]+) CAPITALE$r$, $r$Finanziamento n\. (\d+/\d+)$r$, $r$INTERESSI EUR ([0-9.,]+)$r$),
 ('Finanziamenti e mutui', 20, $r$^Rendiconto al \d{2}/\d{2}/\d{4} del Finanziamento n\.$r$,
   'mutuo: rendiconto annuale', $r$^Rendiconto al (\d{2}/\d{2}/\d{4})$r$, null, $r$Finanziamento n\. ([0-9/]+)$r$, null),
 ('Finanziamenti e mutui', 30, $r$^Finanziamenti Rateali - Piano di (Pre )?Ammortamento$r$,
   'mutuo: piano di ammortamento', null, $r$Importo accordato: ([0-9.,]+) EUR$r$, $r$Numero delibera: (\d+)$r$, $r$Tipo finanziamento: (.{3,60}?) Importo accordato$r$),
 ('Finanziamenti e mutui', 40, $r$Oggetto: FOND$r$,
   'mutuo: comunicazione sul Fondo di garanzia', null, null, null, null),
 ('Finanziamenti e mutui', 50, $r$^Spett\.le Banca Nazionale del Lavoro$r$,
   'lettera alla BNL', null, null, null, null),
 ('Finanziamenti e mutui', 60, $r$^Page: \d+ Document Name: untitled BNL$r$,
   'BNL: documento di gestione (testo parziale)', null, null, null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);

-- ---------- regole: PEC e comunicazioni ----------
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, extra_re)
select v.* from (values
 ('PEC e comunicazioni', 10, $r$^FROM: .{0,200}SUBJECT: CONSEGNA:$r$, 'PEC: ricevuta di avvenuta consegna', $r$DATE: \w{3}, (\d{1,2} \w{3} \d{4})$r$, $r$SUBJECT: CONSEGNA: (.{3,100}?) ALLEGATI$r$),
 ('PEC e comunicazioni', 20, $r$^FROM: .{0,200}SUBJECT: ACCETTAZIONE:$r$, 'PEC: ricevuta di accettazione', $r$DATE: \w{3}, (\d{1,2} \w{3} \d{4})$r$, $r$SUBJECT: ACCETTAZIONE: (.{3,100}?) ALLEGATI$r$),
 ('PEC e comunicazioni', 30, $r$^FROM: .{0,200}SUBJECT: POSTA CERTIFICATA:$r$, 'PEC: messaggio di posta certificata', $r$DATE: \w{3}, (\d{1,2} \w{3} \d{4})$r$, $r$SUBJECT: POSTA CERTIFICATA: (.{3,100}?) ALLEGATI$r$),
 ('PEC e comunicazioni', 35, $r$^FROM: .{0,200}SUBJECT:$r$, 'PEC: messaggio o ricevuta', $r$DATE: \w{3}, (\d{1,2} \w{3} \d{4})$r$, $r$SUBJECT: (.{3,100}?) ALLEGATI$r$),
 ('PEC e comunicazioni', 40, $r$^Pagina \d+ di \d+ Data: .{0,120}Tipo: Ricevuta di avvenuta consegna$r$, 'PEC: ricevuta di avvenuta consegna (stampa)', $r$^Pagina \d+ di \d+ Data: (\d{1,2} \w+ \d{4})$r$, $r$Oggetto: (?:CONSEGNA|POSTA CERTIFICATA): (.{3,100}?) Allegati$r$),
 ('PEC e comunicazioni', 50, $r$^Pagina \d+ di \d+ Data: .{0,120}Tipo: Ricevuta di accettazione$r$, 'PEC: ricevuta di accettazione (stampa)', $r$^Pagina \d+ di \d+ Data: (\d{1,2} \w+ \d{4})$r$, $r$Oggetto: ACCETTAZIONE: (.{3,100}?) Allegati$r$),
 ('PEC e comunicazioni', 60, $r$^Pagina \d+ di \d+ Data: .{0,60}Tipo:$r$, 'PEC: messaggio (stampa)', $r$^Pagina \d+ di \d+ Data: (\d{1,2} \w+ \d{4})$r$, $r$Oggetto: (.{3,100}?) Allegati$r$),
 ('PEC e comunicazioni', 70, $r$^Pagina \d+ di \d+ Data: \d{1,2} \w+ \d{4}$r$, 'PEC: messaggio (stampa)', $r$^Pagina \d+ di \d+ Data: (\d{1,2} \w+ \d{4})$r$, null),
 ('PEC e comunicazioni', 80, $r$^\d{2}/\d{2}/\d{2}, \d{2}:\d{2} Gmail - ACCETTAZIONE:$r$, 'PEC: ricevuta di accettazione (stampa da Gmail)', $r$^(\d{2}/\d{2}/\d{2})$r$, null),
 ('PEC e comunicazioni', 90, $r$^Serial ID: \w{3}-\d{2}-\d{4}$r$, 'PEC: messaggio (stampa)', $r$^Serial ID: (\w{3}-\d{2}-\d{4})$r$, null),
 ('PEC e comunicazioni', 100, $r$^Telecom Italia Trust Technologies$r$, 'PEC: comunicazione del gestore (Telecom Italia Trust Technologies)', null, null),
 ('PEC e comunicazioni', 110, $r$^\S+, \d{2}/\d{2}/\d{4} A tutti i clienti/fornitori Oggetto: Comun$r$, 'comunicazione a clienti e fornitori', $r$^\S+, (\d{2}/\d{2}/\d{4})$r$, $r$Oggetto: (.{3,100}?) (?:Gentile|Spett|Si comunica|Con la presente)$r$),
 ('PEC e comunicazioni', 120, $r$^ ?La sottoscritta \w+ \w+ amministratrice$r$, 'dichiarazione dell''amministratrice', null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);

-- ---------- regole: Utenze ----------
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, numero_re, periodo_re)
select v.* from (values
 ('Utenze', 10, $r$Enel Energia - Mercato libero dell'energia$r$, 'bolletta energia elettrica (Enel Energia)', $r$fattura elettronica n\. \d+ del (\d{2}/\d{2}/\d{4})$r$, $r$fattura elettronica n\. (\d+)$r$, $r$Periodo ([A-Z]{3}\. \d{4}(?: - [A-Z]{3}\. \d{4})?)$r$),
 ('Utenze', 20, $r$ABC Napoli azienda speciale$r$, 'bolletta acqua (ABC Napoli)', null, null, null),
 ('Utenze', 30, $r$rif\. bolletta\* data di emissione numero cliente \d+ \d{2}\.\d{2}\.\d{4}$r$, 'bolletta gas o luce (Eni)', $r$numero cliente \d+ (\d{2}\.\d{2}\.\d{4})$r$, $r$numero cliente (\d+) \d{2}\.\d{2}\.\d{4}$r$, null),
 ('Utenze', 35, $r$Eni rif\. bolletta\* data di emissione numero cliente gas e luce \d+ \d{2}\.\d{2}\.\d{4}$r$, 'bolletta gas e luce (Eni)', $r$numero cliente gas e luce \d+ (\d{2}\.\d{2}\.\d{4})$r$, $r$numero cliente gas e luce (\d+) \d{2}\.\d{2}\.\d{4}$r$, null),
 ('Utenze', 40, $r$Servizio di Maggior Tutela$r$, 'bolletta energia (servizio di maggior tutela)', null, null, null),
 ('Utenze', 50, $r$RAI-Radiotelevisione italiana Spa$r$, 'canone RAI (abbonamento speciale)', $r$Torino, (\w+ \d{4})$r$, $r$Protocollo: (TV \d+)$r$, null),
 ('Utenze', 60, $r$Mandato per addebito .{0,30}Octopus Energy$r$, 'mandato SEPA di addebito (Octopus Energy)', null, null, null),
 ('Utenze', 70, $r$^Eni Plenitude$r$, 'bolletta (Eni Plenitude)', null, null, null),
 ('Utenze', 80, $r$publiservizi@pec$r$, 'PEC del consorzio idrico (Publiservizi)', $r$Data: (\d{1,2} \w+ \d{4})$r$, null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, numero_re, periodo_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);
