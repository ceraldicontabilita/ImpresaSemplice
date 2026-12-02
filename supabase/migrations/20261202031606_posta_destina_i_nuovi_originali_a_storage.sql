-- Destinazione dei nuovi allegati della posta. La disattivazione dei lettori
-- Drive è separata e si decide dopo la prova dei giri e delle code residue.
insert into public.impostazioni(chiave,valore)
values ('posta_destinazione_storage','si')
on conflict (chiave) do update set valore=excluded.valore;

select cron.schedule('posta-storage-ingressi', '* * * * *', $job$
  select public.avvia_funzione('originali-ingressi-storage', '{"limite":2}'::jsonb)
  where exists (
    select 1 from public.posta_storage_inbox
    where (stato = 'attesa' and riprova_il <= now())
       or (stato = 'prenotato' and preso_il < now() - interval '5 minutes')
  )
$job$);
