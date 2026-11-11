-- 1) Un documento già «conservato» si rilegge se la nuova lettura trova almeno un estratto che quadra
--    (succede quando il lettore viene corretto): prima tornava «già presente» e la correzione non arrivava.
-- 2) Due copie identiche lette nello stesso momento non vanno più in errore (conflitto su sha256).
create or replace function public.carica_documento_banca(p jsonb)
 returns jsonb
 language plpgsql
 set search_path to ''
as $function$
declare
  v_sha text := p->>'sha256';
  v_docid uuid; v_esito text; x jsonb; v_idx int := 0;
  v_conto uuid; v_estr uuid; v_ini numeric; v_fin numeric; v_somma numeric; v_esist record;
  n_ok int := 0; n_gia int := 0; n_no int := 0; note text[] := '{}';
  v_quadra_nuovo boolean := exists (select 1 from jsonb_array_elements(coalesce(p->'estratti', '[]'::jsonb)) e where e->>'motivo_scarto' is null);
begin
  select id, esito_lettura into v_docid, v_esito from public.documenti where sha256 = v_sha;
  if found and (v_esito = 'letto' or (v_esito = 'conservato' and not v_quadra_nuovo))
     and not coalesce((p->>'rileggi')::boolean, false) then
    if p->>'drive_id' is not null then
      insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
      values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
    end if;
    return jsonb_build_object('esito', 'gia_presente', 'documento_id', v_docid);
  end if;
  if v_docid is null then
    insert into public.documenti(sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura)
    values (v_sha, 'da_classificare', p->>'nome', 'application/pdf', (p->>'dimensione')::bigint, now(), 'conservato')
    on conflict (sha256) do nothing
    returning id into v_docid;
    if v_docid is null then
      -- un'altra lettura dello stesso contenuto ha appena registrato il documento: questa e' una copia
      select id into v_docid from public.documenti where sha256 = v_sha;
      if p->>'drive_id' is not null then
        insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
        values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
      end if;
      return jsonb_build_object('esito', 'gia_presente', 'documento_id', v_docid);
    end if;
  else
    update public.documenti set letto_il = now(), motivo = null where id = v_docid;
  end if;
  if p->>'drive_id' is not null then
    insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
    values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
  end if;
  perform public.registra_testo(v_docid, p->>'testo', (p->>'pagine')::int);

  for x in select value from jsonb_array_elements(coalesce(p->'estratti', '[]'::jsonb)) loop
    v_idx := v_idx + 1;
    begin
      if x->>'motivo_scarto' is not null then raise exception 'NO:%', x->>'motivo_scarto'; end if;
      v_ini := (x->>'saldo_iniziale')::numeric; v_fin := (x->>'saldo_finale')::numeric;
      select coalesce(sum((m->>'i')::numeric), 0) into v_somma from jsonb_array_elements(x->'movimenti') m;
      if v_ini is null or v_fin is null then raise exception 'NO:saldo iniziale o finale non letto'; end if;
      if v_ini + v_somma <> v_fin then
        raise exception 'NO:non quadra: % + % = %, saldo finale scritto % (differenza %)', v_ini, v_somma, v_ini + v_somma, v_fin, v_fin - v_ini - v_somma;
      end if;
      insert into public.conti(banca, iban, intestazione) values (x->>'banca', x->>'iban', x->>'intestazione') on conflict (iban) do nothing;
      select id into strict v_conto from public.conti where iban = x->>'iban';
      select e.saldo_iniziale, e.saldo_finale, e.documento_id into v_esist from public.estratti e
      where e.conto_id = v_conto and e.data_fine = (x->>'data_fine')::date;
      if found then
        if v_esist.saldo_iniziale = v_ini and v_esist.saldo_finale = v_fin then
          n_gia := n_gia + 1;
        else
          raise exception 'NO:estratto al % già presente da un altro file con saldi diversi (%, %): da verificare', x->>'data_fine', v_esist.saldo_iniziale, v_esist.saldo_finale;
        end if;
        continue;
      end if;
      insert into public.estratti(documento_id, indice, conto_id, data_inizio, data_fine, saldo_iniziale, saldo_finale)
      values (v_docid, v_idx, v_conto, (x->>'data_inizio')::date, (x->>'data_fine')::date, v_ini, v_fin)
      returning id into v_estr;
      insert into public.movimenti_banca(estratto_id, conto_id, riga, data_contabile, data_valuta, importo, descrizione)
      select v_estr, v_conto, o::int, (m->>'d')::date, nullif(m->>'v', '')::date, (m->>'i')::numeric, m->>'t'
      from jsonb_array_elements(x->'movimenti') with ordinality as t(m, o);
      n_ok := n_ok + 1;
    exception when others then
      n_no := n_no + 1;
      note := note || (coalesce(x->>'iban', '?') || ' al ' || coalesce(x->>'data_fine', '?') || ': ' ||
              case when sqlerrm like 'NO:%' then substr(sqlerrm, 4) else sqlstate || ' ' || sqlerrm end);
    end;
  end loop;

  if n_ok + n_gia > 0 then
    update public.documenti set tipo = 'estratto_conto', esito_lettura = 'letto',
      motivo = case when n_gia + n_no = 0 then null else concat_ws('; ',
        case when n_gia > 0 then n_gia || ' estratti già presenti da altri file' end,
        case when n_no > 0 then n_no || ' non entrati: ' || array_to_string(note, '; ') end) end
    where id = v_docid;
    v_esito := 'letto';
  else
    update public.documenti set esito_lettura = 'conservato',
      tipo = case when jsonb_array_length(coalesce(p->'estratti', '[]'::jsonb)) > 0 then 'estratto_conto' else 'da_classificare' end,
      motivo = coalesce(nullif(array_to_string(note, '; '), ''), p->>'motivo', 'conservato con testo e riferimenti, in attesa di un lettore')
    where id = v_docid;
    v_esito := 'conservato';
  end if;
  return jsonb_build_object('esito', v_esito, 'documento_id', v_docid, 'estratti_entrati', n_ok,
    'gia_presenti', n_gia, 'non_entrati', n_no, 'note', to_jsonb(note));
end
$function$;

-- Gli estratti messi da parte perché «non quadravano» con il lettore vecchio tornano in coda
-- (tutte le copie Drive del documento), e si risposteranno nella cartella giusta.
update public.drive_pdf f set stato = 'da_leggere', tentativi = 0, esito = null, spostato_il = null, spostato_in = null
from public.documenti_posizioni p join public.documenti d on d.id = p.documento_id
where p.drive_id = f.drive_id and d.tipo = 'estratto_conto' and d.esito_lettura = 'conservato' and d.motivo ilike '%non quadra%';
-- Il PDF andato in errore per il conflitto torna in coda.
update public.drive_pdf set stato = 'da_leggere', tentativi = 0, esito = null where esito = 'errore_tecnico' and motivo like '%23505%';
