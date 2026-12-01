-- SOLO database isolato con fixture di test-presenze.sql già eseguite e patch rettifiche applicata.
select set_config('test.ammesso','si',false);
insert into public.missioni values
 (90,'00000000-0000-0000-0000-000000000001','2026-09-10','2026-09-11','Roma','conclusa',null,10,null);
do $$
declare r jsonb; s jsonb; t jsonb; id_invio bigint;
begin
  r:=public.presenze_riepilogo_mese('2026-09-01');
  if jsonb_array_length(r->'missioni')<>1 or jsonb_array_length(r->'missioni_non_presenti')<>0 then raise exception 'fixture missione unica'; end if;
  id_invio:=public.presenze_invio_con_riepilogo('2026-09-01','email',r->>'testo');
  update public.missioni set dal='2026-10-10',al='2026-10-11' where id=90;
  s:=public.presenze_riepilogo_mese('2026-09-01');
  if jsonb_array_length(s->'missioni')<>0 or jsonb_array_length(s->'missioni_non_presenti')<>1
    or not (s->>'ha_dati')::boolean or not (s->>'rettifica_vuoto')::boolean then raise exception 'missione uscita: rettifica non comunicabile'; end if;
  if s#>>'{missioni_non_presenti,0,dal}'<>'2026-09-10' or position('non più nel mese rispetto al precedente invio' in s->>'testo')=0 then raise exception 'periodo precedente mancante'; end if;
  perform public.presenze_invio_con_riepilogo('2026-09-01','email',s->>'testo');
  t:=public.presenze_riepilogo_mese('2026-09-01');
  if t is distinct from s then raise exception 'rettifica ping-pong dopo invio'; end if;
  perform public.presenze_invio_con_riepilogo('2026-09-01','email',t->>'testo');
  if public.presenze_riepilogo_mese('2026-09-01') is distinct from s then raise exception 'carry-forward perso dopo secondo invio'; end if;
  if (select riepilogo from public.presenze_invii where id=id_invio) is distinct from r then raise exception 'primo invio alterato'; end if;
  -- Rientro nello stesso mese: la voce precedente non resta fra le assenze dal mese.
  update public.missioni set dal='2026-09-15',al='2026-09-16' where id=90;
  t:=public.presenze_riepilogo_mese('2026-09-01');
  if jsonb_array_length(t->'missioni')<>1 or jsonb_array_length(t->'missioni_non_presenti')<>0
    or (t->>'rettifica_vuoto')::boolean then raise exception 'rientro missione'; end if;
  perform public.presenze_invio_con_riepilogo('2026-09-01','email',t->>'testo');
  if public.presenze_riepilogo_mese('2026-09-01') is distinct from t then raise exception 'rientro instabile'; end if;
  -- Una seconda uscita deve citare l'ultimo periodo realmente comunicato.
  update public.missioni set dal='2026-10-15',al='2026-10-16' where id=90;
  t:=public.presenze_riepilogo_mese('2026-09-01');
  if t#>>'{missioni_non_presenti,0,dal}'<>'2026-09-15' then raise exception 'seconda uscita usa periodo obsoleto'; end if;
  -- Un mese mai comunicato rimane vuoto, senza false rettifiche.
  t:=public.presenze_riepilogo_mese('2026-08-01');
  if (t->>'ha_dati')::boolean or (t->>'rettifica_vuoto')::boolean or t->>'testo'<>'' then raise exception 'rettifica inventata'; end if;
end $$;

-- Anche l'ultima nota/presenza, richiesta o quantità mensile può sparire dal prospetto.
insert into public.presenze(dipendente_id,data,voce,nota) values
 ('00000000-0000-0000-0000-000000000001','2026-08-01','presente','Unica nota');
insert into public.richieste_assenza values
 (90,'00000000-0000-0000-0000-000000000001','2026-07-01','2026-07-01','permesso','approvata',2,null);
insert into public.permessi_mensili values
 ('00000000-0000-0000-0000-000000000001','2026-06-01',2);
do $$
declare r jsonb; s jsonb; m date;
begin
  foreach m in array array[date '2026-08-01',date '2026-07-01',date '2026-06-01'] loop
    r:=public.presenze_riepilogo_mese(m);
    perform public.presenze_invio_con_riepilogo(m,'email',r->>'testo');
    if m=date '2026-08-01' then update public.presenze set nota=null where data=m;
    elsif m=date '2026-07-01' then update public.richieste_assenza set stato='annullata' where id=90;
    else update public.permessi_mensili set ore_confermate=null where mese=m; end if;
    s:=public.presenze_riepilogo_mese(m);
    if not (s->>'ha_dati')::boolean or not (s->>'rettifica_vuoto')::boolean or jsonb_array_length(s->'missioni_non_presenti')<>0 then raise exception 'rettifica generica mancante %',m; end if;
    perform public.presenze_invio_con_riepilogo(m,'email',s->>'testo');
    if public.presenze_riepilogo_mese(m) is distinct from s then raise exception 'rettifica generica instabile %',m; end if;
  end loop;
end $$;
select 'Rettifiche move-out/move-back, ultimo dato e stabilità: verificate' as esito;
