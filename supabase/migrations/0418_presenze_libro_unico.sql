-- 0418 - Fogli presenze del Libro unico dentro il Foglio presenze (titolare, 19/11/2026)
-- 1) presenze_consulente_leggi(): i fogli del Libro unico non hanno la riga «STAMPA DI CONTROLLO»,
--    quindi la lettura dei giorni si ferma anche a «Modello per procedure» (piede della pagina).
--    Senza questo taglio le voci del piede (es. «AI Ass.za ingiustif.») finivano sull'ultimo giorno.
-- 2) presenze_consulente_ultimo: se per la stessa persona e lo stesso giorno ci sono due fogli,
--    vale il foglio del Libro unico (stampa definitiva), poi il documento più recente.
-- Dopo la migrazione: select public.presenze_consulente_leggi();

do $do$
declare v_def text;
begin
  select pg_get_functiondef(p.oid) into v_def
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'presenze_consulente_leggi';
  if v_def like '%Modello per procedure%' then return; end if;
  if v_def not like '%split_part(regexp_replace(testo, ''^.*ENTRATA USCITA '', ''''), '' STAMPA DI'', 1) as resto%' then
    raise exception 'presenze_consulente_leggi: testo atteso non trovato';
  end if;
  v_def := replace(v_def,
    'split_part(regexp_replace(testo, ''^.*ENTRATA USCITA '', ''''), '' STAMPA DI'', 1) as resto',
    'split_part(split_part(regexp_replace(testo, ''^.*ENTRATA USCITA '', ''''), '' STAMPA DI'', 1), '' Modello per procedure'', 1) as resto');
  -- chi lancia la lettura dal database (senza utente) deve poterla usare; dalla pagina resta il controllo
  v_def := replace(v_def,
    'if not public.ammesso() then raise exception',
    'if (select auth.role()) in (''anon'', ''authenticated'') and not public.ammesso() then raise exception');
  execute v_def;
end
$do$;

create or replace view public.presenze_consulente_ultimo with (security_invoker = true) as
 select distinct on (pc.dipendente_id, pc.data) pc.dipendente_id,
    pc.data,
    pc.codice,
    pc.ore,
    pc.ore2,
    pc.riga,
    pc.documento_id,
    ( select x.drive_id
           from public.documenti_posizioni x
          where x.documento_id = pc.documento_id
          order by x.id
         limit 1) as drive_id
   from public.presenze_consulente pc
     join public.documenti d on d.id = pc.documento_id
  order by pc.dipendente_id, pc.data,
           (d.sottotipo like 'presenze: foglio del Libro unico%') desc nulls last,
           d.creato_il desc;
