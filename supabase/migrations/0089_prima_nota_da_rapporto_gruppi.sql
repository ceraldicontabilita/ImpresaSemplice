-- Dal rapporto «Fatture ricevute 2026» del titolare alla prima nota (versione con la scelta fra importi uguali e i pagamenti di gruppo). Idempotente: si può rilanciare quando arrivano nuove fatture.
-- Regole (vecchio gestionale):
--  • contanti → Prima Nota Cassa, data = data del pagamento se indicata, altrimenti data della fattura; dichiarazione del titolare;
--  • bonifico, SDD, assegno → Prima Nota Banca. Il movimento si cerca per data e importo; se più d'uno, per riferimento
--    (numero assegno, rif. bonifico) nella causale; se non c'è per importo (pagamento di gruppo), per fornitore nella causale.
--    Un solo candidato = «riconciliato» (e collegamento fattura-movimento); altrimenti «dichiarato» o «da verificare»;
--  • Mastercard SumUp e carte: registri a parte, righe «dichiarate» (l'estratto non è ancora letto per quei giorni);
--  • una carta compare due volte nel rapporto (riga carta e addebito Nexi): si registra una volta sola;
--  • nessuna data inventata: un pagamento dichiarato senza data resta senza data;
--  • fattura non ancora letta, ambigua o senza metodo: finisce in prima_nota_scarti con il motivo.

alter table public.prima_nota_scarti add column if not exists risolto_il timestamptz;

create or replace function public.prima_nota_da_report()
returns table (righe_prima_nota integer, riconciliate integer, collegamenti integer, scarti_aperti integer)
language plpgsql security definer set search_path = ''
as $$
declare
  r record;
  ids uuid[];
  fid uuid;
  fforn text;
  voce text;
  parti text[];
  voci text[];
  ha_carta boolean;
  rimane numeric;
  sgn integer;
  quota numeric;
  tipo_m text;
  data_m date;
  imp_m numeric;
  rif text;
  reg text;
  mov_id bigint;
  n_mov integer;
  n_mov2 integer;
  mov_id2 bigint;
  esito_r text;
  nota_r text;
  n_pn integer := 0;
  n_ric integer := 0;
  n_col integer := 0;
  fonte_r constant text := 'rapporto Fatture ricevute 2026 del titolare (12/11/2026)';
begin
  for r in select * from public.report_fatture_2026 order by id loop
    select array_agg(f.id) into ids
    from public.fatture f
    where f.verso = 'ricevuta' and f.numero = r.numero and f.data = r.data
      and coalesce(f.nota_credito, false) = (r.tipo = 'N')
      and (abs(abs(f.totale) - abs(r.totale)) <= 0.011
           or abs(abs(coalesce(f.netto_da_pagare, f.totale)) - abs(r.totale)) <= 0.011);

    if ids is null then
      if r.pagato <> 0 then
        insert into public.prima_nota_scarti (report_id, motivo, dettaglio)
        values (r.id, 'fattura non ancora letta', r.numero || ' del ' || r.data)
        on conflict (report_id) do nothing;
      end if;
      continue;
    elsif array_length(ids, 1) > 1 then
      insert into public.prima_nota_scarti (report_id, motivo, dettaglio)
      values (r.id, 'fattura ambigua', r.numero || ' del ' || r.data)
      on conflict (report_id) do nothing;
      continue;
    end if;
    fid := ids[1];
    update public.prima_nota_scarti set risolto_il = now() where report_id = r.id and risolto_il is null;

    if r.pagato = 0 or r.stato = 'D' then
      continue;
    end if;

    select upper(split_part(coalesce(s.denominazione, ''), ' ', 1)) into fforn
    from public.fatture f join public.soggetti s on s.id = f.soggetto_id where f.id = fid;

    voci := case when r.movimenti is null or r.movimenti = '' then array[]::text[] else string_to_array(r.movimenti, ';') end;
    ha_carta := coalesce(r.movimenti, '') ~ '(^|;)C,';
    if coalesce(btrim(r.metodo), '') = '' and cardinality(voci) = 0 then
      insert into public.prima_nota_scarti (report_id, motivo, dettaglio)
      values (r.id, 'metodo di pagamento non indicato', r.numero || ' del ' || r.data)
      on conflict (report_id) do nothing;
      continue;
    end if;

    rimane := abs(r.pagato);
    sgn := case when r.pagato < 0 then -1 else 1 end;

    foreach voce in array voci loop
      exit when rimane <= 0.005;
      parti := string_to_array(voce, ',');
      tipo_m := parti[1];
      if tipo_m = 'N' and ha_carta then continue; end if;
      data_m := parti[2]::date;
      imp_m := parti[3]::numeric;
      rif := nullif(parti[4], '');
      quota := least(rimane, imp_m);
      reg := case tipo_m when 'B' then 'banca' when 'S' then 'sumup' when 'F' then 'cassa' else 'carta' end;
      esito_r := 'dichiarato'; nota_r := null; mov_id := null;

      if tipo_m = 'B' then
        select count(*), min(m.id) into n_mov, mov_id
        from public.movimenti_banca m
        where m.data_contabile = data_m and abs(m.importo) = imp_m;
        if n_mov > 1 and rif is not null then
          select count(*), min(m.id) into n_mov, mov_id
          from public.movimenti_banca m
          where m.data_contabile = data_m and abs(m.importo) = imp_m and m.descrizione ilike '%' || rif || '%';
        end if;
        if n_mov > 1 then
          -- importi uguali nello stesso giorno: si assegna il primo movimento non ancora usato da un'altra fattura
          select count(*), min(m.id) into n_mov2, mov_id2
          from public.movimenti_banca m
          where m.data_contabile = data_m and abs(m.importo) = imp_m
            and (rif is null or m.descrizione ilike '%' || rif || '%')
            and not exists (select 1 from public.prima_nota p
                             where p.movimento_id = m.id and p.annullato_il is null and p.fattura_id <> fid);
          if n_mov2 >= 1 then
            n_mov := 1; mov_id := mov_id2; nota_r := 'scelto tra movimenti uguali dello stesso giorno, non ancora usati';
          end if;
        end if;
        if n_mov = 0 and rif is not null then
          -- pagamento di gruppo: vale il movimento più grande che contiene il riferimento
          with c as (
            select m.id, abs(m.importo) as a from public.movimenti_banca m
            where m.data_contabile = data_m and m.descrizione ilike '%' || rif || '%' and abs(m.importo) >= imp_m)
          select count(*) filter (where a = (select max(a) from c)), (array_agg(id order by a desc))[1]
            into n_mov, mov_id from c;
          if n_mov = 1 then nota_r := 'movimento di importo diverso: pagamento di gruppo'; end if;
        end if;
        if n_mov = 0 and fforn <> '' then
          select count(*), min(m.id) into n_mov, mov_id
          from public.movimenti_banca m
          where m.data_contabile = data_m and m.importo < 0 and upper(m.descrizione) like '%' || fforn || '%';
          if n_mov = 1 then nota_r := 'movimento di importo diverso: pagamento di gruppo'; end if;
        end if;
        if n_mov = 1 then
          esito_r := 'riconciliato';
        else
          mov_id := null; esito_r := 'da_verificare'; nota_r := null;
          nota_r := case when n_mov = 0 then 'movimento bancario non trovato' else 'più movimenti compatibili' end;
        end if;
      end if;

      insert into public.prima_nota (registro, data, importo, fattura_id, movimento_id, riferimento, metodo, esito, nota, fonte)
      select reg, data_m, -sgn * quota, fid, mov_id, rif, r.metodo, esito_r, nota_r, fonte_r
      where not exists (
        select 1 from public.prima_nota p
        where p.fattura_id = fid and p.registro = reg and coalesce(p.data, date '0001-01-01') = coalesce(data_m, date '0001-01-01')
          and p.importo = -sgn * quota and coalesce(p.riferimento, '') = coalesce(rif, '') and p.fonte = fonte_r and p.annullato_il is null);
      if found then
        n_pn := n_pn + 1;
        if esito_r = 'riconciliato' then n_ric := n_ric + 1; end if;
        if esito_r = 'riconciliato' and sgn = 1 and r.tipo = 'F' then
          begin
            insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
            select mov_id, fid, quota, 'titolare', 'Rapporto «Fatture ricevute 2026» del titolare (12/11/2026): ' || coalesce(r.metodo, 'pagamento')
              || coalesce(' ' || rif, '')
            where not exists (select 1 from public.banca_collegamenti k
                               where k.movimento_id = mov_id and k.fattura_id = fid and k.annullato_il is null);
            if found then n_col := n_col + 1; end if;
          exception when others then
            update public.prima_nota set nota = coalesce(nota || ' · ', '') || 'collegamento non scritto: ' || sqlerrm
            where fattura_id = fid and movimento_id = mov_id and fonte = fonte_r and annullato_il is null;
          end;
        end if;
      end if;
      rimane := rimane - quota;
    end loop;

    if rimane > 0.005 then
      if cardinality(voci) = 0 then
        reg := case when r.metodo = 'contanti' then 'cassa' when r.metodo = 'carta' then 'carta' else 'banca' end;
        data_m := case when reg = 'cassa' then coalesce(r.data_pagamento, r.data) else r.data_pagamento end;
        esito_r := 'dichiarato';
        nota_r := case when reg = 'cassa' then null else 'pagamento dichiarato dal titolare, nessun movimento indicato' end;
      else
        reg := case when r.metodo = 'contanti' then 'cassa' when r.metodo = 'carta' then 'carta' else 'banca' end;
        data_m := r.data_pagamento; esito_r := 'da_verificare';
        nota_r := 'quota pagata senza movimento indicato nel rapporto';
      end if;
      insert into public.prima_nota (registro, data, importo, fattura_id, riferimento, metodo, esito, nota, fonte)
      select reg, data_m, -sgn * rimane, fid, null, r.metodo, esito_r, nota_r, fonte_r
      where not exists (
        select 1 from public.prima_nota p
        where p.fattura_id = fid and p.registro = reg and coalesce(p.data, date '0001-01-01') = coalesce(data_m, date '0001-01-01')
          and p.importo = -sgn * rimane and coalesce(p.riferimento, '') = '' and p.fonte = fonte_r and p.annullato_il is null);
      if found then n_pn := n_pn + 1; end if;
    end if;
  end loop;

  return query select n_pn, n_ric, n_col,
    (select count(*)::integer from public.prima_nota_scarti where risolto_il is null);
end;
$$;

revoke all on function public.prima_nota_da_report() from public, anon, authenticated;

-- Le righe «da verificare» create dalla versione precedente si annullano (con motivo, nulla si cancella) e si rielaborano.
update public.prima_nota
   set annullato_il = now(), annullato_motivo = 'rielaborata con la regola dei pagamenti di gruppo (0089)'
 where esito = 'da_verificare' and annullato_il is null
   and fonte = 'rapporto Fatture ricevute 2026 del titolare (12/11/2026)';
