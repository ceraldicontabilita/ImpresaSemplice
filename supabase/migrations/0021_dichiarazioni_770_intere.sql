-- DA APPLICARE (in attesa di conferma del titolare).
-- Un PDF può essere la dichiarazione 770 intera: se un suo quadro è già presente da un file a parte,
-- la dichiarazione intera non si scarta (contiene anche gli altri quadri); si scarta solo il file
-- che contiene quel solo quadro (p.unico = true).
create or replace function public.carica_770(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_dic uuid; v_q uuid; v_esist uuid; r jsonb; i int := 0; v_unico boolean := coalesce((p->>'unico')::boolean, true);
begin
  insert into public.dichiarazioni_770(identificativo, progressivo, data_invio, anno_modello)
  values (p->>'identificativo', p->>'progressivo', (p->>'data_invio')::date, (p->>'anno_modello')::int)
  on conflict (identificativo) do update set progressivo = excluded.progressivo
  returning id into v_dic;

  select id into v_esist from public.d770_quadri
  where dichiarazione_id = v_dic and quadro = p->>'quadro' and modulo = coalesce((p->>'modulo')::int, 1);
  if v_esist is not null then
    if (select documento_id from public.d770_quadri where id = v_esist) = (p->>'documento_id')::uuid then
      return jsonb_build_object('esito', 'gia_letto');
    end if;
    if v_unico then
      update public.documenti set tipo = 'dichiarazione_770', esito_lettura = 'scartato',
        motivo = format('stesso quadro %s modulo %s della dichiarazione %s già presente da un altro file', p->>'quadro', coalesce(p->>'modulo', '1'), p->>'identificativo')
      where id = (p->>'documento_id')::uuid and esito_lettura <> 'letto';
    else
      update public.documenti set tipo = 'dichiarazione_770', esito_lettura = 'letto', categoria = null,
        anno_riferimento = (p->>'anno_modello')::int - 1, motivo = 'dichiarazione 770 intera'
      where id = (p->>'documento_id')::uuid;
    end if;
    return jsonb_build_object('esito', 'copia');
  end if;

  insert into public.d770_quadri(dichiarazione_id, quadro, modulo, documento_id)
  values (v_dic, p->>'quadro', coalesce((p->>'modulo')::int, 1), (p->>'documento_id')::uuid) returning id into v_q;

  for r in select * from jsonb_array_elements(p->'righi') loop
    i := i + 1;
    insert into public.d770_righi(quadro_id, n, sezione, mese, anno, ritenute, crediti, versato, interessi, ravvedimento,
      note, tributo, regione, data_versamento, sospeso, testo)
    values (v_q, i, r->>'sezione', (r->>'mese')::int, (r->>'anno')::int, (r->>'ritenute')::numeric, (r->>'crediti')::numeric,
      (r->>'versato')::numeric, (r->>'interessi')::numeric, coalesce((r->>'ravvedimento')::boolean, false), r->>'note',
      r->>'tributo', r->>'regione', (r->>'data_versamento')::date, (r->>'sospeso')::numeric, r->>'testo');
  end loop;

  update public.documenti set tipo = 'dichiarazione_770', esito_lettura = 'letto', categoria = null,
    anno_riferimento = (p->>'anno_modello')::int - 1,
    motivo = case when jsonb_array_length(coalesce(p->'da_controllare', '[]')) > 0
                  then 'da controllare: ' || (select string_agg(x, '; ') from jsonb_array_elements_text(p->'da_controllare') x)
                  when not v_unico then 'dichiarazione 770 intera' end
  where id = (p->>'documento_id')::uuid;
  return jsonb_build_object('esito', 'letto', 'righi', i);
end $$;
revoke execute on function public.carica_770(jsonb) from public, anon, authenticated;
