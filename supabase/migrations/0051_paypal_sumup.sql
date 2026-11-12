-- PayPal e SumUp (titolare, 12/11/2026): ogni pagamento fatto con PayPal o con la carta va agganciato, anche per le
-- fatture storiche (senza avvisi). PayPal entra da due fonti con la stessa tabella e la stessa chiave (ID transazione):
--   * gli estratti PDF su Drive (MSR/CSR, «PayPal_mm-aaaa»): lettore `leggi_paypal`, entrano solo se la somma dei
--     movimenti in euro fa saldo finale meno saldo iniziale, al centesimo;
--   * l'API PayPal (Transaction Search), funzione `paypal-sync`, con le credenziali messe dal titolare tra i segreti.
-- Ogni pagamento PayPal è seguito dal suo finanziamento (carta, bonifico dal conto, conversione): il finanziamento
-- dal conto si aggancia all'addebito «PAYPAL EUROPE» dell'estratto BPM. Così la catena è: fattura → PayPal → banca o carta.
-- SumUp: la funzione `sumup-sync` scarica dall'API SumUp transazioni e versamenti; qui si tengono i totali del giorno.

create table public.paypal_estratti (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  dal date, al date, saldo_iniziale numeric, saldo_finale numeric, movimenti integer,
  letto_il timestamptz not null default now()
);
create table public.paypal_movimenti (
  transaction_id text primary key,
  data date not null,
  tipo text,
  controparte text,
  email text,
  valuta text not null,
  lordo numeric, tariffa numeric,
  netto numeric not null,
  fonte text not null check (fonte in ('estratto', 'api')),
  documento_id uuid references public.documenti(id) on delete set null,
  finanziamento text,             -- carta, conto (bonifico/addebito dal conto), conversione, saldo
  finanziamento_id text,          -- la transazione PayPal che ha portato i soldi
  movimento_banca_id bigint references public.movimenti_banca(id),
  dati_api jsonb,
  creato_il timestamptz not null default now()
);
create index on public.paypal_movimenti (data);
create table public.sumup_transazioni (
  codice text primary key, data timestamptz not null, importo numeric not null, valuta text, stato text, tipo text,
  metodo text, dati jsonb, creato_il timestamptz not null default now()
);
create table public.sumup_versamenti (
  id text primary key, riferimento text, data date not null, tipo text, importo numeric, commissione numeric, stato text,
  codice_transazione text, dati jsonb, creato_il timestamptz not null default now()
);
alter table public.fatture_estere add column paypal_id text references public.paypal_movimenti(transaction_id);

do $$ declare t text; begin
  foreach t in array array['paypal_estratti', 'paypal_movimenti', 'sumup_transazioni', 'sumup_versamenti'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('revoke insert, update, delete, truncate on public.%I from authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

-- Lettura del testo dell'estratto PayPal: periodo, saldi e una riga per «ID:» con data, tipo, controparte e importi.
create or replace function public.analizza_paypal(p_testo text) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  righe text[] := regexp_split_to_array(coalesce(p_testo, ''), '\n');
  r text; valuta text; blocco text[] := '{}'; out jsonb := '[]'; m text[]; ultimo int := -1; ordine int := 0;
  v_data date; v_lordo numeric; v_tar numeric; v_netto numeric; v_tipo text; v_nome text; v_mail text; v_resto text;
  tipi text := '^(Pagamento Express Checkout|Pagamento preautorizzato utenza|Pagamento sito web|Pagamento con PayPal Checkout|Pagamento PayPal|Pagamento|Versamento generico con carta|Bonifico bancario sul conto PayPal|Conversione di valuta generica|Accredito di trasferimento|Rimborso di pagamento|Rimborso|Prelievo generico con carta|Trasferimento generico|Storno|Annullamento)';
  inizio date; fine date; s_ini numeric; s_fin numeric; att boolean := false;
  i int;
begin
  m := regexp_match(p_testo, 'ID PayPal: \S+ (\d{1,2})/(\d{1,2})/(\d{2,4}) - (\d{1,2})/(\d{1,2})/(\d{2,4})');
  if m is not null then
    inizio := make_date(case when length(m[3]) = 2 then 2000 + m[3]::int else m[3]::int end, m[2]::int, m[1]::int);
    fine := make_date(case when length(m[6]) = 2 then 2000 + m[6]::int else m[6]::int end, m[5]::int, m[4]::int);
  end if;
  s_ini := public.importo_testo(replace((regexp_match(p_testo, 'Saldo disponibile iniziale (-?[\d.]+,\d{2})'))[1], '-', ''))
           * case when (regexp_match(p_testo, 'Saldo disponibile iniziale (-?)'))[1] = '-' then -1 else 1 end;
  s_fin := public.importo_testo(replace((regexp_match(p_testo, 'Saldo disponibile finale (-?[\d.]+,\d{2})'))[1], '-', ''))
           * case when (regexp_match(p_testo, 'Saldo disponibile finale (-?)'))[1] = '-' then -1 else 1 end;
  foreach r in array righe loop
    r := btrim(r);
    m := regexp_match(r, '^Cronologia transazioni - ([A-Z]{3})');
    if m is not null then valuta := m[1]; att := true; blocco := '{}'; continue; end if;
    if not att then continue; end if;
    -- righe di servizio della stampa
    if r = '' or r ~ '^(Data Descrizione Nome|Codice conto commerciante:|PayPal \(Europe\)|Pagina \d+$|Riepilogo|Estratto conto)' then continue; end if;
    m := regexp_match(r, '^ID: ([0-9A-Z]{17})\s*(.*)$');
    if m is not null then
      -- fine di una transazione: nel blocco c'è la riga con data e tre importi
      v_data := null; v_tipo := null; v_nome := ''; v_mail := nullif(m[2], '');
      for i in 1 .. coalesce(array_length(blocco, 1), 0) loop
        declare x text[];
        begin
          x := regexp_match(blocco[i], '^(\d{1,2})/(\d{1,2})/(\d{2,4})\s*(.*?)\s*(-?[\d.]+,\d{2}) (-?[\d.]+,\d{2}) (-?[\d.]+,\d{2})$');
          if x is not null then
            v_data := make_date(case when length(x[3]) = 2 then 2000 + x[3]::int else x[3]::int end, x[2]::int, x[1]::int);
            v_lordo := replace(replace(x[5], '.', ''), ',', '.')::numeric;
            v_tar := replace(replace(x[6], '.', ''), ',', '.')::numeric;
            v_netto := replace(replace(x[7], '.', ''), ',', '.')::numeric;
            v_resto := x[4];
            if v_resto ~ '@' then v_mail := coalesce(v_mail, substring(v_resto from '(\S+@\S+)')); v_resto := regexp_replace(v_resto, '\S+@\S+', ''); end if;
            v_nome := btrim(v_nome || ' ' || v_resto);
          else
            v_resto := blocco[i];
            if v_tipo is null and v_resto ~ tipi then
              v_tipo := substring(v_resto from tipi);
              v_resto := btrim(substr(v_resto, length(v_tipo) + 1));
            end if;
            if v_resto ~ '@' then v_mail := coalesce(v_mail, substring(v_resto from '(\S+@\S+)')); v_resto := regexp_replace(v_resto, '\S+@\S+', ''); end if;
            v_nome := btrim(v_nome || ' ' || v_resto);
          end if;
        end;
      end loop;
      if v_data is not null then
        ordine := ordine + 1;
        out := out || jsonb_build_object('id', m[1], 'data', v_data, 'tipo', coalesce(v_tipo, 'non riconosciuto'),
          'controparte', nullif(v_nome, ''), 'email', v_mail, 'valuta', valuta, 'lordo', v_lordo, 'tariffa', v_tar, 'netto', v_netto, 'ordine', ordine);
        ultimo := ordine;
      end if;
      blocco := '{}';
      continue;
    end if;
    -- un pezzo di email andato a capo subito dopo la riga dell'ID: è della transazione appena chiusa
    if cardinality(blocco) = 0 and ultimo > 0 and r !~ '\s' and r !~ '^\d{1,2}/' and r !~ tipi then
      if r ~ '@' and (out -> -1 ->> 'email') is null then out := jsonb_set(out, '{-1,email}', to_jsonb(r)); end if;
      continue;
    end if;
    blocco := blocco || r;
  end loop;
  return jsonb_build_object('dal', inizio, 'al', fine, 'saldo_iniziale', s_ini, 'saldo_finale', s_fin, 'righe', out);
end $$;

-- Carica un estratto: tutto o niente. Se la somma in euro non fa il saldo, il file prende il titolo «NON QUADRA».
create or replace function public.carica_paypal_estratto(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare a jsonb; t text; somma numeric; n int; x jsonb; y jsonb; i int; fin text;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  a := public.analizza_paypal(t);
  n := jsonb_array_length(a->'righe');
  select sum((r->>'netto')::numeric) into somma from jsonb_array_elements(a->'righe') r where r->>'valuta' = 'EUR';
  if n = 0 or a->>'saldo_iniziale' is null or a->>'saldo_finale' is null
     or coalesce(somma, 0) <> (a->>'saldo_finale')::numeric - (a->>'saldo_iniziale')::numeric
     or n <> (select count(*) from regexp_matches(t, '\mID: [0-9A-Z]{17}', 'g')) then
    update public.documenti set categoria = 'PayPal - estratti', motivo = 'estratto PayPal non quadra: movimenti '
      || coalesce(somma::text, 'nessuno') || ' contro saldo ' || coalesce((a->>'saldo_finale')::numeric - (a->>'saldo_iniziale')::numeric, 0)::text
    where id = p_documento;
    return 'non quadra';
  end if;
  if exists (select 1 from public.paypal_estratti e where e.dal = (a->>'dal')::date and e.al = (a->>'al')::date and e.documento_id <> p_documento) then
    update public.documenti set categoria = 'Da eliminare - Estratti PayPal doppi', motivo = 'estratto PayPal dello stesso periodo già letto da un altro file'
    where id = p_documento;
    return 'doppio';
  end if;
  for i in 0 .. n - 1 loop
    x := a->'righe'->i; y := a->'righe'->(i + 1);
    fin := null;
    -- il finanziamento è la riga subito dopo: stesso giorno, stessa valuta, importo opposto
    if (x->>'netto')::numeric < 0 and y is not null and y->>'data' = x->>'data' and y->>'valuta' = x->>'valuta'
       and (y->>'netto')::numeric = -(x->>'netto')::numeric then
      fin := case y->>'tipo' when 'Versamento generico con carta' then 'carta' when 'Bonifico bancario sul conto PayPal' then 'conto'
        when 'Conversione di valuta generica' then 'conversione' when 'Accredito di trasferimento' then 'conto' else null end;
    end if;
    insert into public.paypal_movimenti (transaction_id, data, tipo, controparte, email, valuta, lordo, tariffa, netto, fonte, documento_id, finanziamento, finanziamento_id)
    values (x->>'id', (x->>'data')::date, x->>'tipo', x->>'controparte', x->>'email', x->>'valuta', (x->>'lordo')::numeric,
      (x->>'tariffa')::numeric, (x->>'netto')::numeric, 'estratto', p_documento, fin, case when fin is not null then y->>'id' end)
    on conflict (transaction_id) do update set
      finanziamento = coalesce(public.paypal_movimenti.finanziamento, excluded.finanziamento),
      finanziamento_id = coalesce(public.paypal_movimenti.finanziamento_id, excluded.finanziamento_id),
      controparte = coalesce(public.paypal_movimenti.controparte, excluded.controparte),
      email = coalesce(public.paypal_movimenti.email, excluded.email),
      documento_id = coalesce(public.paypal_movimenti.documento_id, excluded.documento_id);
  end loop;
  insert into public.paypal_estratti (documento_id, dal, al, saldo_iniziale, saldo_finale, movimenti)
  values (p_documento, (a->>'dal')::date, (a->>'al')::date, (a->>'saldo_iniziale')::numeric, (a->>'saldo_finale')::numeric, n)
  on conflict (documento_id) do nothing;
  update public.documenti set categoria = 'PayPal - estratti', anno_riferimento = extract(year from (a->>'al')::date)::int,
    motivo = 'estratto PayPal letto: ' || n || ' movimenti' where id = p_documento;
  return 'letto';
end $$;

-- I finanziamenti dal conto si agganciano all'addebito PayPal dell'estratto della banca: stesso importo,
-- da 1 giorno prima a 7 dopo, «PAYPAL» nella causale, un solo candidato e movimento non già usato.
create or replace function public.aggancia_paypal_banca() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  with c as (
    select p.transaction_id, (array_agg(m.id order by abs(m.data_contabile - p.data), m.id))[1] mov, count(*) quanti
    from public.paypal_movimenti p
    join public.movimenti_banca m on m.importo = -p.netto and m.data_contabile between p.data - 1 and p.data + 7
      and m.descrizione ~* 'paypal'
      and not exists (select 1 from public.paypal_movimenti q where q.movimento_banca_id = m.id)
    where p.movimento_banca_id is null and p.valuta = 'EUR' and p.netto > 0
      and p.tipo in ('Bonifico bancario sul conto PayPal', 'Accredito di trasferimento')
    group by p.transaction_id
  )
  update public.paypal_movimenti p set movimento_banca_id = c.mov from c where c.transaction_id = p.transaction_id and c.quanti = 1;
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function public.leggi_paypal(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ '^Codice conto commerciante: \S+ ID PayPal'
      and not exists (select 1 from public.paypal_estratti e where e.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like 'estratto PayPal non quadra%'
    order by (select length(t2.testo) from public.documenti_testo t2 where t2.documento_id = d.id) desc
    limit p_limite
  loop
    perform public.carica_paypal_estratto(r.id);
    n := n + 1;
  end loop;
  perform public.aggancia_paypal_banca();
  perform public.aggancia_fatture_estere();
  perform public.avvisi_fatture_estere();
  return n;
end $$;

-- Fatture estere: prima il pagamento PayPal (stesso importo e valuta, fino a 5 giorni prima e 30 dopo la fattura,
-- nome del fornitore nella controparte o nell'email, un solo candidato), poi la banca come prima.
create or replace function public.aggancia_fatture_estere() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int; k int;
begin
  with c as (
    select f.documento_id, (array_agg(p.transaction_id order by p.data))[1] as pp, count(*) as quanti
    from public.fatture_estere f
    join public.paypal_movimenti p
      on p.valuta = f.valuta and p.netto = -f.totale
     and p.data between f.data - 5 and f.data + 30
     and lower(coalesce(p.controparte, '') || ' ' || coalesce(p.email, '')) like '%' || lower(substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})')) || '%'
     and not exists (select 1 from public.fatture_estere g where g.paypal_id = p.transaction_id)
    where f.paypal_id is null and f.movimento_id is null and f.totale > 0 and f.data is not null
      and substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})') is not null
    group by f.documento_id
  )
  update public.fatture_estere f set paypal_id = c.pp from c where c.documento_id = f.documento_id and c.quanti = 1;
  get diagnostics n = row_count;

  with c as (
    select f.documento_id, (array_agg(m.id order by m.data_contabile))[1] as mov, count(*) as quanti
    from public.fatture_estere f
    join public.movimenti_banca m
      on m.importo between -(f.totale + 2.00) and -f.totale
     and m.data_contabile between f.data - 5 and f.data + 45
     and lower(m.descrizione) like '%' || lower(substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})')) || '%'
    where f.movimento_id is null and f.paypal_id is null and f.valuta = 'EUR' and f.totale > 0 and f.data is not null
      and substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})') is not null
    group by f.documento_id
  )
  update public.fatture_estere f set movimento_id = c.mov
  from c where c.documento_id = f.documento_id and c.quanti = 1;
  get diagnostics k = row_count;

  update public.fatture_estere f set pagamento = case
      when f.paypal_id is not null then (
        select 'pagata con PayPal il ' || to_char(p.data, 'DD/MM/YYYY') || ' (' || p.transaction_id || ')'
          || case
               when p.finanziamento = 'conto' and q.movimento_banca_id is not null then
                 ', addebitata in banca il ' || (select to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                   from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = q.movimento_banca_id)
               when p.finanziamento = 'conto' then ', con addebito sul conto: movimento in banca non ancora trovato'
               when p.finanziamento = 'carta' then ', con la carta collegata a PayPal: si chiude con l''estratto della carta'
               when p.finanziamento = 'conversione' then ', convertita da euro sul conto PayPal'
               else ''
             end
        from public.paypal_movimenti p left join public.paypal_movimenti q on q.transaction_id = p.finanziamento_id
        where p.transaction_id = f.paypal_id)
      when f.movimento_id is not null then (select 'addebito in banca del ' || to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                                              || case when -m.importo > f.totale then ', con ' || replace(to_char(-m.importo - f.totale, 'FM9990.00'), '.', ',') || ' € di commissioni' else '' end
                                            from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = f.movimento_id)
      when f.metodo_letto = 'trattenuta sui versamenti' then 'trattenuta dal fornitore sui versamenti: nessun pagamento da cercare in banca'
      when f.metodo_letto = 'PayPal' then 'pagata con PayPal: movimento PayPal non ancora trovato (estratto PayPal o API)'
      when f.metodo_letto = 'eBay' then 'pagata su eBay: si aggancia con l''estratto della carta o del conto usato'
      when f.metodo_letto = 'carta' then 'pagata con carta: si aggancia con l''estratto della carta'
      when f.metodo_letto = 'addebito automatico' then 'addebito automatico: movimento in banca non trovato'
      else 'pagamento non trovato: banca, carta o PayPal'
    end;
  return n + k;
end $$;

-- L'avviso al titolare si chiude quando il pagamento è agganciato (PayPal o banca).
create or replace function public.avvisi_fatture_estere() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  insert into public.avvisi (tipo, per, documento_id, testo, scadenza)
  select 'fattura_estera_integrazione', 'commercialista', f.documento_id,
         'Fattura estera di ' || f.fornitore || ' (' || f.paese || ', ' || f.id_iva || ')'
         || coalesce(' n. ' || f.numero, '') || coalesce(' del ' || to_char(f.data, 'DD/MM/YYYY'), '')
         || ', totale ' || coalesce(replace(to_char(f.totale, 'FM9999999990.00'), '.', ',') || ' ' || f.valuta, 'non letto')
         || ': ' || f.tipo_proposto || ', da trasmettere allo SDI entro il ' || to_char(f.scadenza_integrazione, 'DD/MM/YYYY')
         || case when f.data_ricezione is null then ' (data di ricezione non nota: scadenza calcolata dalla data della fattura)' else '' end || '.',
         f.scadenza_integrazione
  from public.fatture_estere f where not f.storica
  on conflict (tipo, documento_id) do nothing;
  get diagnostics n = row_count;

  insert into public.avvisi (tipo, per, documento_id, testo)
  select 'fattura_estera_pagamento', 'titolare', f.documento_id,
         'Fattura estera di ' || f.fornitore || coalesce(' n. ' || f.numero, '') || ': ' || f.pagamento || '.'
  from public.fatture_estere f
  where not f.storica and f.movimento_id is null and f.paypal_id is null and f.metodo_letto is distinct from 'trattenuta sui versamenti'
  on conflict (tipo, documento_id) do update set testo = excluded.testo where public.avvisi.stato = 'aperto';

  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  from public.fatture_estere f
  where a.tipo = 'fattura_estera_pagamento' and a.documento_id = f.documento_id and a.stato = 'aperto'
    and (f.movimento_id is not null or f.paypal_id is not null);
  return n;
end $$;

-- Elenco della pagina con il pagamento PayPal.
drop view public.fatture_estere_elenco;
create view public.fatture_estere_elenco with (security_invoker = true) as
select f.*, d.nome_file,
  (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id,
  m.data_contabile as data_pagamento, -m.importo as importo_pagato,
  pp.data as data_paypal, pp.finanziamento as finanziamento_paypal,
  (select a.testo from public.avvisi a where a.documento_id = f.documento_id and a.tipo = 'fattura_estera_integrazione' and a.stato = 'aperto') as avviso_commercialista,
  (select a.testo from public.avvisi a where a.documento_id = f.documento_id and a.tipo = 'fattura_estera_pagamento' and a.stato = 'aperto') as avviso_pagamento
from public.fatture_estere f
join public.documenti d on d.id = f.documento_id
left join public.movimenti_banca m on m.id = f.movimento_id
left join public.paypal_movimenti pp on pp.transaction_id = f.paypal_id;
grant select on public.fatture_estere_elenco to authenticated;

-- SumUp: totali del giorno (Europa/Roma) delle transazioni riuscite, l'unico dato POS che serve.
create or replace view public.sumup_giorni with (security_invoker = true) as
select (t.data at time zone 'Europe/Rome')::date as giorno, count(*) as transazioni, sum(t.importo) as totale
from public.sumup_transazioni t
where t.stato = 'SUCCESSFUL' and coalesce(t.tipo, 'PAYMENT') = 'PAYMENT'
group by 1;
grant select on public.sumup_giorni to authenticated;

-- Le funzioni che parlano con PayPal e SumUp si chiamano come le altre, con la chiave del giro.
create or replace function public.avvia_funzione(p_nome text, p_corpo jsonb default '{}') returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_chiave text; v_id bigint;
begin
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/' || p_nome,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := p_corpo, timeout_milliseconds := 120000) into v_id;
  return v_id;
end $$;
revoke execute on function public.avvia_funzione(text, jsonb) from public, anon, authenticated;

select cron.schedule('leggi-paypal', '6-59/15 * * * *', $$select public.leggi_paypal(100)$$);
-- le API: ogni ora; la funzione non fa niente finché il titolare non mette le credenziali tra i segreti
select cron.schedule('paypal-sync', '11 * * * *', $$select public.avvia_funzione('paypal-sync')$$);
select cron.schedule('sumup-sync', '41 * * * *', $$select public.avvia_funzione('sumup-sync')$$);
select public.leggi_paypal(100);
