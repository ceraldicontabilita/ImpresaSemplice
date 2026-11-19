-- 0411: mutui letti dentro i PDF (19/11/2026): piani di ammortamento, quietanze di pagamento rata e rendiconti annuali.
-- Nessun dato inventato: ogni cifra viene dal testo del documento; cosa non è scritto resta vuoto.
-- Chiave del finanziamento = ultime 7 cifre del numero (1788/0005217466 e «Numero delibera 905217466» → 5217466).

create or replace function public.mutui_num(t text) returns numeric language sql immutable as
$$ select nullif(replace(replace(t,'.',''),',','.'),'')::numeric $$;

create or replace function public.mutui_data(t text) returns date language sql immutable as
$$ select case when t ~ '^\d\d/\d\d/\d{4}$' then to_date(t,'DD/MM/YYYY') when t ~ '^\d\d/\d\d/\d\d$' then to_date(t,'DD/MM/YY') end $$;

create table if not exists public.mutui_finanziamenti (
  chiave text primary key, numero text, tipo text, importo_accordato numeric, tasso numeric,
  data_stipula date, data_scadenza date, estinto_il date, garanzia text, nota text, aggiornato_il timestamptz not null default now());
create table if not exists public.mutui_piano (
  documento_id uuid not null, rata_n int not null, chiave text not null, fase text not null,
  scadenza date, importo numeric, capitale numeric, interessi numeric, debito_residuo numeric, stato text, creato_il date, nota text,
  primary key (documento_id, rata_n));
create table if not exists public.mutui_pagamenti (
  documento_id uuid primary key, chiave text not null, numero text, rata_n int, scadenza date, data_contabile date,
  totale numeric, capitale numeric, interessi numeric, spese numeric, debito_residuo numeric, quadra boolean, movimento_id bigint);
create table if not exists public.mutui_rendiconti (
  documento_id uuid primary key, chiave text not null, data_rendiconto date, capitale_iniziale numeric, capitale_finale numeric,
  interessi numeric, tasso numeric, data_stipula date, data_scadenza date, tipo text);

do $$ declare t text; begin
  foreach t in array array['mutui_finanziamenti','mutui_piano','mutui_pagamenti','mutui_rendiconti'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where schemaname='public' and tablename=t and policyname='lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop; end $$;

create or replace function public.mutui_leggi() returns jsonb language plpgsql security definer set search_path = public as $$
declare r record; x text[]; k text; n_q int := 0; n_p int := 0; n_r int := 0; n_b int := 0; norm text; ci text; cf text; lbl text;
  cap numeric; inte numeric; spe numeric; tot numeric; creato date; fase text; m record;
begin
  if not (auth.role() = 'service_role' or public.ammesso()) then raise exception 'non autorizzato'; end if;

  -- 1) quietanze di pagamento rata
  for r in select d.id, regexp_replace(t.testo,'\s+',' ','g') as tx from documenti d join documenti_testo t on t.documento_id=d.id where d.sottotipo like 'mutuo: avviso di addebito%' loop
    x := regexp_match(r.tx, 'Finanziamento n\. (\d+/\d+)');
    continue when x is null;
    k := right(regexp_replace(x[1],'\D','','g'),7);
    lbl := (regexp_match(r.tx,'un pagamento tramite EUR ([0-9.,]+) (CAPITALE|INTERESSI)'))[2];
    cap := null; inte := null;
    if lbl = 'CAPITALE' then
      cap := mutui_num((regexp_match(r.tx,'un pagamento tramite EUR ([0-9.,]+) CAPITALE'))[1]);
      inte := mutui_num((regexp_match(r.tx,'INTERESSI EUR ([0-9.,]+)'))[1]);
    elsif lbl = 'INTERESSI' then
      inte := mutui_num((regexp_match(r.tx,'un pagamento tramite EUR ([0-9.,]+) INTERESSI'))[1]);
      cap := mutui_num((regexp_match(r.tx,'CAPITALE EUR ([0-9.,]+)'))[1]);
    end if;
    spe := mutui_num((regexp_match(r.tx,'RECUPERO SPESE EUR ([0-9.,]+)'))[1]);
    tot := mutui_num((regexp_match(r.tx,'EUR ?EUR ([0-9]{1,3}(?:\.[0-9]{3})*,[0-9]{2})-'))[1]);
    insert into mutui_pagamenti (documento_id, chiave, numero, rata_n, scadenza, data_contabile, totale, capitale, interessi, spese, debito_residuo, quadra)
    values (r.id, k, x[1], (regexp_match(r.tx,'RATA N\. (\d+)'))[1]::int, mutui_data((regexp_match(r.tx,'SCADENTE IL (\d\d/\d\d/\d{4})'))[1]),
      mutui_data((regexp_match(r.tx,'Data (\d\d/\d\d/\d{4})'))[1]), tot, cap, inte, spe,
      mutui_num((regexp_match(r.tx,'DEBITO RESIDUO DOPO INCASSO(?:DEBITO RESIDUO DOPO INCASSO)? ?EUR ?(?:EUR)? ?([0-9]{1,3}(?:\.[0-9]{3})*,[0-9]{2})'))[1]),
      case when tot is null or cap is null or inte is null then null else abs(tot - (cap + inte + coalesce(spe,0))) < 0.015 end)
    on conflict (documento_id) do update set chiave=excluded.chiave, numero=excluded.numero, rata_n=excluded.rata_n, scadenza=excluded.scadenza,
      data_contabile=excluded.data_contabile, totale=excluded.totale, capitale=excluded.capitale, interessi=excluded.interessi,
      spese=excluded.spese, debito_residuo=excluded.debito_residuo, quadra=excluded.quadra;
    insert into mutui_finanziamenti (chiave, numero, tipo, garanzia)
    values (k, x[1], regexp_replace((regexp_match(r.tx,'e relativo al (.{1,60}?) (?:FINANZIAMENT|Vi comunichiamo)'))[1],' F$',''),
      case when r.tx ~ 'FGPMI|FONDO DI GARANZIA' then 'Fondo di garanzia per le PMI (FGPMI)' end)
    on conflict (chiave) do update set numero = excluded.numero, garanzia = coalesce(mutui_finanziamenti.garanzia, excluded.garanzia);
    n_q := n_q + 1;
  end loop;

  -- 2) piani di ammortamento della banca
  for r in select d.id, regexp_replace(t.testo,'\s+',' ','g') as tx from documenti d join documenti_testo t on t.documento_id=d.id where d.sottotipo = 'mutuo: piano di ammortamento' loop
    x := regexp_match(r.tx, 'Numero delibera: (\d+)');
    continue when x is null;
    k := right(x[1],7);
    fase := case when r.tx ~ 'Piano di Pre Ammortamento' then 'preammortamento' else 'ammortamento' end;
    creato := mutui_data((regexp_match(r.tx,'Creato il (\d\d/\d\d/\d{4})'))[1]);
    insert into mutui_finanziamenti (chiave, tipo, importo_accordato)
    values (k, (regexp_match(r.tx,'Tipo finanziamento: (.{1,60}?) Importo accordato'))[1], mutui_num((regexp_match(r.tx,'Importo accordato: ([0-9.,]+) EUR'))[1]))
    on conflict (chiave) do update set tipo = coalesce(mutui_finanziamenti.tipo, excluded.tipo), importo_accordato = coalesce(excluded.importo_accordato, mutui_finanziamenti.importo_accordato);
    for m in select * from regexp_matches(r.tx, '(\d+) (\d\d/\d\d/\d{4}) ([0-9.,]+) EUR ([0-9.,]+) EUR ([0-9.,]+) EUR (Pagata|Da Pagare)', 'g') as a(v) loop
      insert into mutui_piano (documento_id, rata_n, chiave, fase, scadenza, importo, capitale, interessi, stato, creato_il)
      values (r.id, m.v[1]::int, k, fase, mutui_data(m.v[2]), mutui_num(m.v[3]), mutui_num(m.v[4]), mutui_num(m.v[5]), m.v[6], creato)
      on conflict (documento_id, rata_n) do update set scadenza=excluded.scadenza, importo=excluded.importo, capitale=excluded.capitale, interessi=excluded.interessi, stato=excluded.stato, creato_il=excluded.creato_il;
    end loop;
    n_p := n_p + 1;
  end loop;

  -- 3) rendiconti annuali
  for r in select d.id, regexp_replace(t.testo,'\s+',' ','g') as tx from documenti d join documenti_testo t on t.documento_id=d.id where d.sottotipo = 'mutuo: rendiconto annuale' loop
    x := regexp_match(r.tx, 'Finanziamento n\. (\d{4}/\d{3}/\d+)');
    continue when x is null;
    k := right(regexp_replace(x[1],'\D','','g'),7);
    insert into mutui_rendiconti (documento_id, chiave, data_rendiconto, capitale_iniziale, capitale_finale, interessi, tasso, data_stipula, data_scadenza, tipo)
    values (r.id, k, mutui_data((regexp_match(r.tx,'Rendiconto al (\d\d/\d\d/\d{4})'))[1]),
      mutui_num((regexp_match(r.tx,'capitale iniziale al \d\d/\d\d/\d{4}: ([0-9.,]+)'))[1]),
      mutui_num((regexp_match(r.tx,'capitale finale al \d\d/\d\d/\d{4}: ([0-9.,]+)'))[1]),
      mutui_num((regexp_match(r.tx,'TOTALE INTERESSI NEL PERIODO ([0-9.,]+)'))[1]),
      (select mutui_num(v[2]) from regexp_matches(r.tx,'(\d\d/\d\d/\d{4}) -+ ([0-9]+,[0-9]+) ?%','g') as a(v) order by mutui_data(v[1]) desc limit 1),
      mutui_data((regexp_match(r.tx,'DATA DI STIPULA/RINEGOZIAZIONE (\d\d/\d\d/\d{4})'))[1]),
      mutui_data((regexp_match(r.tx,'DATA SCADENZA (\d\d/\d\d/\d{4})'))[1]),
      (regexp_match(r.tx,'rendiconto relativo al: (.{1,150}?) intestato a'))[1])
    on conflict (documento_id) do update set chiave=excluded.chiave, data_rendiconto=excluded.data_rendiconto, capitale_iniziale=excluded.capitale_iniziale,
      capitale_finale=excluded.capitale_finale, interessi=excluded.interessi, tasso=excluded.tasso, data_stipula=excluded.data_stipula, data_scadenza=excluded.data_scadenza, tipo=excluded.tipo;
    insert into mutui_finanziamenti (chiave) values (k) on conflict (chiave) do nothing;
    n_r := n_r + 1;
  end loop;

  -- dati del finanziamento dall'ultimo rendiconto
  update mutui_finanziamenti f set
    tasso = coalesce(u.tasso, f.tasso), data_stipula = coalesce(u.data_stipula, f.data_stipula), data_scadenza = coalesce(u.data_scadenza, f.data_scadenza),
    tipo = coalesce(f.tipo, u.tipo), aggiornato_il = now()
  from (select distinct on (chiave) * from mutui_rendiconti order by chiave, data_rendiconto desc) u where u.chiave = f.chiave;

  -- 4) legame con il movimento di banca: stesso importo e data contabile entro 4 giorni (uno solo, non già usato)
  update mutui_pagamenti p set movimento_id = (
    select mb.id from movimenti_banca mb
    where mb.importo = -p.totale and mb.data_contabile between p.data_contabile - 2 and p.data_contabile + 4
      and not exists (select 1 from mutui_pagamenti q where q.movimento_id = mb.id and q.documento_id <> p.documento_id)
    order by abs(mb.data_contabile - p.data_contabile), mb.id limit 1)
  where p.movimento_id is null;

  return jsonb_build_object('quietanze', n_q, 'piani', n_p, 'rendiconti', n_r);
end $$;
revoke all on function public.mutui_leggi() from public, anon;
grant execute on function public.mutui_leggi() to authenticated, service_role;
