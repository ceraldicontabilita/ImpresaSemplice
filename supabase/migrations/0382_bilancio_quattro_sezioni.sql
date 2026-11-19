-- 0382: pagine «Piano dei conti» e «Bilancio» (19/11/2026, richiesta del titolare: «Sì, parti con Bilancio e Piano dei conti»).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire (la lettura aggiorna le stesse righe). Nessuna parola di cancellazione.
-- Fonte: le stampe «BILANCIO 4 SEZIONI» dello studio (bilancio di verifica con attività/passività e costi/ricavi) già archiviate e lette (documenti_testo).
-- Ogni riga di stampa ha una voce a sinistra (attività / costi) e una a destra (passività / ricavi): il lato si ricava dall'ordine della riga; le righe con una sola voce
-- si assegnano alla colonna con codice precedente più vicino (codici sempre crescenti dentro una colonna). Nulla viene creduto sulla fiducia:
--   la lettura vale solo se la somma dei conti di primo livello coincide con i totali stampati nel documento («quadra»); altrimenti si salva solo l'esito, senza le righe.
-- Nessun importo è inventato o ricalcolato; i conti con segno contrario (per esempio un conto banca a debito) restano dal lato in cui li ha stampati lo studio.
create table if not exists public.bilanci_4sezioni (
  documento_id uuid primary key references public.documenti(id),
  esercizio integer, periodo_al date, data_stampa date,
  tot_attivita numeric, tot_passivita numeric, tot_costi numeric, tot_ricavi numeric, utile numeric,
  n_conti integer, ambigue integer, quadra boolean, note text,
  letto_il timestamptz not null default now()
);
create table if not exists public.bilancio_conti (
  documento_id uuid not null references public.documenti(id),
  sezione text not null check (sezione in ('patrimoniale', 'economico')),
  riga integer not null,
  lato text not null check (lato in ('sx', 'dx')),
  codice text not null, livello integer not null, descrizione text not null,
  saldo_non_rettificato numeric, rettifiche numeric, saldo_finale numeric,
  primary key (documento_id, sezione, riga, lato)
);
alter table public.bilanci_4sezioni enable row level security;
alter table public.bilancio_conti enable row level security;
do $p$ declare t text; begin
  foreach t in array array['bilanci_4sezioni', 'bilancio_conti'] loop
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;

create or replace function public.bilancio4_numero(t text) returns numeric language sql immutable set search_path to '' as
$$ select replace(replace(t, '.', ''), ',', '.')::numeric $$;

-- Una riga di stampa → le sue voci (una o due): codice, descrizione, importi in colonna.
create or replace function public.bilancio4_voci(p_riga text) returns table(codice text, descrizione text, importi numeric[])
language plpgsql immutable set search_path to '' as $f$
declare t text[] := regexp_split_to_array(btrim(p_riga), '\s+'); n integer := coalesce(array_length(t, 1), 0); ini integer[] := '{}'; i integer; k integer; fine integer; idx integer; tok text; m text[]; prefisso text;
begin
  for i in 1..n loop
    if t[i] ~ '^\d{2}(\.\d{2}){0,4}$' and i < n and t[i + 1] ~ '^[A-Za-zÀ-ù''(]' and (i = 1 or t[i - 1] ~ ',\d{2}$') then ini := ini || i; end if;
  end loop;
  if coalesce(array_length(ini, 1), 0) = 0 or ini[1] <> 1 then return; end if;
  for k in 1..array_length(ini, 1) loop
    fine := case when k < array_length(ini, 1) then ini[k + 1] - 1 else n end;
    codice := t[ini[k]]; importi := '{}'; prefisso := null; idx := fine;
    while idx > ini[k] loop
      tok := t[idx];
      if tok ~ '^\d+(\.\d{3})*,\d{2}$' then importi := array[public.bilancio4_numero(tok)] || importi; idx := idx - 1;
      else
        m := regexp_match(tok, '^(.+?)(\d+(?:\.\d{3})*,\d{2})$');
        if m is not null then importi := array[public.bilancio4_numero(m[2])] || importi; prefisso := m[1]; idx := idx - 1; end if;
        exit;
      end if;
    end loop;
    descrizione := btrim(array_to_string(t[ini[k] + 1:idx], ' ') || coalesce(' ' || prefisso, ''));
    return next;
  end loop;
end $f$;

-- Lettura di una stampa in 4 sezioni → le voci con il lato (sx = attività / costi, dx = passività / ricavi). Quattro varianti per le righe con una sola voce:
-- (1) colonne che continuano da pagina a pagina e lato del conto «padre»; (2) come la 1 ma con le colonne che ripartono a ogni pagina; (3) e (4) senza il conto «padre».
create or replace function public.bilancio4_parse(p_testo text, p_var integer) returns jsonb language plpgsql immutable set search_path to '' as $f$
declare ln record; v jsonb; e jsonb; sez text; lastl integer[]; lastr integer[]; n_riga integer := 0; nv integer; i integer; v_lato text; c integer[]; okl boolean; okr boolean; pl integer; pr integer; j integer;
  imp numeric[]; v_nr numeric; v_rt numeric; v_fi numeric; desc_t text; acc jsonb := '[]'::jsonb; amb integer := 0; reset_pagina boolean := p_var in (2, 4); usa_padre boolean := p_var in (1, 2);
  padre text; l_padre text; solo_lato text; prec_sola boolean := false; cod text;
begin
  for ln in select x.l, x.n from regexp_split_to_table(p_testo, E'\n') with ordinality as x(l, n) order by x.n loop
    if ln.l ~ 'STATO PATRIMONIALE' then if reset_pagina or sez is distinct from 'patrimoniale' then lastl := null; lastr := null; prec_sola := false; end if; sez := 'patrimoniale'; continue;
    elsif ln.l ~ 'CONTO ECONOMICO' then if reset_pagina or sez is distinct from 'economico' then lastl := null; lastr := null; prec_sola := false; end if; sez := 'economico'; continue; end if;
    if sez is null then continue; end if;
    select coalesce(jsonb_agg(jsonb_build_object('c', q.codice, 'd', q.descrizione, 'i', to_jsonb(q.importi))), '[]'::jsonb) into v from public.bilancio4_voci(ln.l) q;
    nv := jsonb_array_length(v); if nv = 0 then continue; end if;
    n_riga := n_riga + 1;
    for i in 0..nv - 1 loop
      e := v -> i; cod := e ->> 'c'; c := string_to_array(cod, '.')::integer[];
      if nv = 2 then v_lato := case when i = 0 then 'sx' else 'dx' end;
      else
        l_padre := null;
        if usa_padre and array_length(c, 1) > 1 then
          padre := regexp_replace(cod, '\.\d{2}$', '');
          select x.el ->> 'lato' into l_padre from jsonb_array_elements(acc) with ordinality as x(el, ord) where x.el ->> 'sezione' = sez and x.el ->> 'codice' = padre order by x.ord desc limit 1;
        end if;
        okl := lastl is null or c > lastl; okr := lastr is null or c > lastr;
        pl := 0; pr := 0;
        if lastl is not null then for j in 1..least(array_length(c, 1), array_length(lastl, 1)) loop exit when c[j] <> lastl[j]; pl := j; end loop; end if;
        if lastr is not null then for j in 1..least(array_length(c, 1), array_length(lastr, 1)) loop exit when c[j] <> lastr[j]; pr := j; end loop; end if;
        if l_padre is not null then v_lato := l_padre;
        elsif usa_padre and prec_sola and solo_lato is not null and ((solo_lato = 'sx' and okl) or (solo_lato = 'dx' and okr)) then v_lato := solo_lato;
        elsif okl and not okr then v_lato := 'sx';
        elsif okr and not okl then v_lato := 'dx';
        elsif okl and okr then
          if pl > pr then v_lato := 'sx'; elsif pr > pl then v_lato := 'dx';
          elsif lastl is not null and lastr is not null and abs(c[1] - lastl[1]) <> abs(c[1] - lastr[1]) then v_lato := case when abs(c[1] - lastl[1]) < abs(c[1] - lastr[1]) then 'sx' else 'dx' end;
          else v_lato := 'sx'; amb := amb + 1; end if;
        else v_lato := 'sx'; amb := amb + 1; end if;
      end if;
      if v_lato = 'sx' then lastl := c; else lastr := c; end if;
      select array_agg(x::numeric) into imp from jsonb_array_elements_text(e -> 'i') x;
      desc_t := e ->> 'd'; v_rt := null;
      if coalesce(array_length(imp, 1), 0) = 0 then continue;
      elsif array_length(imp, 1) = 1 then v_nr := imp[1]; v_fi := imp[1];
      elsif array_length(imp, 1) = 2 then v_nr := imp[1]; v_fi := imp[2];
      else
        if abs(imp[array_length(imp, 1) - 2] + imp[array_length(imp, 1) - 1] - imp[array_length(imp, 1)]) < 0.005 or abs(imp[array_length(imp, 1) - 2] - imp[array_length(imp, 1) - 1] - imp[array_length(imp, 1)]) < 0.005 then
          v_nr := imp[array_length(imp, 1) - 2]; v_rt := imp[array_length(imp, 1) - 1]; v_fi := imp[array_length(imp, 1)];
        else v_nr := imp[array_length(imp, 1) - 1]; v_fi := imp[array_length(imp, 1)]; desc_t := desc_t || ' ' || replace(imp[1]::text, '.', ','); end if;
      end if;
      acc := acc || jsonb_build_object('riga', n_riga, 'lato', v_lato, 'sezione', sez, 'codice', cod, 'livello', array_length(c, 1), 'descrizione', desc_t, 'nr', v_nr, 'rt', v_rt, 'fi', v_fi);
    end loop;
    if nv = 1 then solo_lato := v_lato; prec_sola := true; else prec_sola := false; end if;
  end loop;
  return jsonb_build_object('acc', acc, 'amb', amb);
end $f$;

create or replace function public.bilancio4_leggi() returns integer language plpgsql security definer set search_path to '' as $f$
declare d record; v_n integer := 0; var integer; r jsonb; acc jsonb; v_amb integer; v_es integer; v_al date; v_st date; v_conti integer; tot_sx_p numeric; tot_dx_p numeric; tot_sx_e numeric; tot_dx_e numeric;
  blocco_p text; blocco_e text; nums_p numeric[]; nums_e numeric[]; quadra boolean; nota text; v_utile numeric; testo_n text; var_ok integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for d in select dd.id, tt.testo from public.documenti dd join public.documenti_testo tt on tt.documento_id = dd.id where tt.testo ~ 'BILANCIO 4 SEZIONI' loop
    testo_n := regexp_replace(d.testo, '\s+', ' ', 'g');
    blocco_p := substring(testo_n from 'Totale Attivit.*?Totale a pareggio'); blocco_e := substring(testo_n from 'Totale Costi.*?Totale a pareggio');
    nums_p := array(select public.bilancio4_numero(m[1]) from regexp_matches(coalesce(blocco_p, ''), '(\d+(?:\.\d{3})*,\d{2})', 'g') m);
    nums_e := array(select public.bilancio4_numero(m[1]) from regexp_matches(coalesce(blocco_e, ''), '(\d+(?:\.\d{3})*,\d{2})', 'g') m);
    quadra := false; var_ok := null;
    for var in 1..4 loop
      r := public.bilancio4_parse(d.testo, var); acc := r -> 'acc'; v_amb := (r ->> 'amb')::integer;
      select coalesce(sum(x.fi) filter (where x.sezione = 'patrimoniale' and x.lato = 'sx' and x.livello = 1), 0), coalesce(sum(x.fi) filter (where x.sezione = 'patrimoniale' and x.lato = 'dx' and x.livello = 1), 0),
             coalesce(sum(x.fi) filter (where x.sezione = 'economico' and x.lato = 'sx' and x.livello = 1), 0), coalesce(sum(x.fi) filter (where x.sezione = 'economico' and x.lato = 'dx' and x.livello = 1), 0), count(*)
        into tot_sx_p, tot_dx_p, tot_sx_e, tot_dx_e, v_conti from jsonb_to_recordset(acc) as x(riga integer, lato text, sezione text, codice text, livello integer, descrizione text, nr numeric, rt numeric, fi numeric);
      quadra := v_conti > 0 and tot_sx_p = any(nums_p) and tot_dx_p = any(nums_p) and tot_sx_e = any(nums_e) and tot_dx_e = any(nums_e);
      if quadra then var_ok := var; exit; end if;
    end loop;
    if not quadra then r := public.bilancio4_parse(d.testo, 1); acc := r -> 'acc'; v_amb := (r ->> 'amb')::integer;
      select coalesce(sum(x.fi) filter (where x.sezione = 'patrimoniale' and x.lato = 'sx' and x.livello = 1), 0), coalesce(sum(x.fi) filter (where x.sezione = 'patrimoniale' and x.lato = 'dx' and x.livello = 1), 0),
             coalesce(sum(x.fi) filter (where x.sezione = 'economico' and x.lato = 'sx' and x.livello = 1), 0), coalesce(sum(x.fi) filter (where x.sezione = 'economico' and x.lato = 'dx' and x.livello = 1), 0), count(*)
        into tot_sx_p, tot_dx_p, tot_sx_e, tot_dx_e, v_conti from jsonb_to_recordset(acc) as x(riga integer, lato text, sezione text, codice text, livello integer, descrizione text, nr numeric, rt numeric, fi numeric);
    end if;
    v_es := (regexp_match(d.testo, 'ESERCIZIO\s+(20\d{2})'))[1]::integer;
    v_al := coalesce(to_date((regexp_match(d.testo, 'dal\s+al\s+(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'), to_date((regexp_match(d.testo, 'DAL\s+\d{2}/\d{2}/\d{4}\s+AL\s+(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'), case when v_es is not null then make_date(v_es, 12, 31) end);
    v_es := coalesce(v_es, extract(year from v_al)::integer);
    v_st := to_date((regexp_match(d.testo, 'Data\s+di\s+stampa\s+(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
    v_utile := public.bilancio4_numero((regexp_match(testo_n, 'Utile del periodo (\d+(?:\.\d{3})*,\d{2})'))[1]);
    nota := case when v_conti = 0 then 'nessun conto letto: formato di stampa diverso'
                 when quadra then 'quadra con i totali stampati (lettura ' || var_ok || ')' else 'non quadra con i totali stampati (formato di stampa diverso o riga non letta): righe non salvate' end;
    insert into public.bilanci_4sezioni (documento_id, esercizio, periodo_al, data_stampa, tot_attivita, tot_passivita, tot_costi, tot_ricavi, utile, n_conti, ambigue, quadra, note, letto_il)
    values (d.id, v_es, v_al, v_st, tot_sx_p, tot_dx_p, tot_sx_e, tot_dx_e, v_utile, v_conti, v_amb, quadra, nota, now())
    on conflict (documento_id) do update set esercizio = excluded.esercizio, periodo_al = excluded.periodo_al, data_stampa = excluded.data_stampa, tot_attivita = excluded.tot_attivita, tot_passivita = excluded.tot_passivita,
      tot_costi = excluded.tot_costi, tot_ricavi = excluded.tot_ricavi, utile = excluded.utile, n_conti = excluded.n_conti, ambigue = excluded.ambigue, quadra = excluded.quadra, note = excluded.note, letto_il = now();
    if quadra then
      insert into public.bilancio_conti (documento_id, sezione, riga, lato, codice, livello, descrizione, saldo_non_rettificato, rettifiche, saldo_finale)
      select d.id, x.sezione, x.riga, x.lato, x.codice, x.livello, x.descrizione, x.nr, x.rt, x.fi from jsonb_to_recordset(acc) as x(riga integer, lato text, sezione text, codice text, livello integer, descrizione text, nr numeric, rt numeric, fi numeric)
      on conflict (documento_id, sezione, riga, lato) do update set codice = excluded.codice, livello = excluded.livello, descrizione = excluded.descrizione, saldo_non_rettificato = excluded.saldo_non_rettificato, rettifiche = excluded.rettifiche, saldo_finale = excluded.saldo_finale;
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end $f$;

-- Importi negativi: nelle stampe più vecchie un saldo di segno contrario porta il «-» in coda (per esempio «1.660,20-»): si legge come numero negativo.
-- (le funzioni bilancio4_numero e bilancio4_voci sono qui sopra già nella versione che li gestisce)

-- Viste per le pagine. Le stampe del 2017, 2019 e 2021 hanno un formato diverso (dettaglio dei partitari nelle righe) e non quadrano coi totali: restano «non lette», senza righe.
create or replace view public.bilanci_4sezioni_elenco with (security_invoker = true) as
select b.*, (select x.drive_id from public.documenti_posizioni x where x.documento_id = b.documento_id order by x.id limit 1) as drive_id
  from public.bilanci_4sezioni b;

create or replace view public.piano_dei_conti_elenco with (security_invoker = true) as
select distinct on (c.sezione, c.codice, c.lato) c.sezione, c.codice, c.lato, c.livello, c.descrizione,
       b.esercizio as ultimo_esercizio, b.periodo_al as ultimo_periodo, c.saldo_finale as ultimo_saldo,
       (select array_agg(distinct b2.esercizio order by b2.esercizio) from public.bilancio_conti c2 join public.bilanci_4sezioni b2 on b2.documento_id = c2.documento_id
         where c2.sezione = c.sezione and c2.codice = c.codice) as anni
  from public.bilancio_conti c join public.bilanci_4sezioni b on b.documento_id = c.documento_id
 where b.quadra
 order by c.sezione, c.codice, c.lato, b.periodo_al desc, b.data_stampa desc nulls last;
