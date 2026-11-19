-- 0420: chi è ammesso può leggere i promemoria del titolare (la scheda «Domande per il titolare» della pagina Controlli).
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='promemoria_titolare' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.promemoria_titolare for select using ((select public.ammesso()));
  end if;
end $$;
