-- 0646: acconti recuperati sul cedolino (voce 000306) per dipendente_id (titolare 23/11/2026: «parti dagli acconti»).
-- La tabella recuperi_acconto_cedolino (47 righe, 15 persone) legava la persona per TESTO. Ora ha dipendente_id con chiave esterna (nell'albero),
-- compilato da dipendente_id_da_nome per le righe esistenti e da trigger per le nuove. La vista paghe_cedolini e la funzione saldo_dipendente_al
-- agganciano il recupero per dipendente_id (e anno/mese), non più per nome. Le colonne e i risultati delle due non cambiano (stesse 47 righe agganciate).
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('recuperi_acconto_cedolino', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna')
on conflict do nothing;

alter table public.recuperi_acconto_cedolino add column if not exists dipendente_id uuid references public.dipendenti(id);
create trigger dipendente_id_compila before insert or update of dipendente on public.recuperi_acconto_cedolino for each row execute function public.dipendente_id_compila();
update public.recuperi_acconto_cedolino set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;

do $$
declare d text; f text;
begin
  d := pg_get_viewdef('public.paghe_cedolini'::regclass);
  if d like '%(r.dipendente = p.dipendente)%' then
    d := replace(regexp_replace(d, ';\s*$', ''), '(r.dipendente = p.dipendente)', '(r.dipendente_id = p.dipendente_id)');
    execute 'create or replace view public.paghe_cedolini with (security_invoker = true) as ' || d;
  end if;
  f := pg_get_functiondef('public.saldo_dipendente_al(text,date)'::regprocedure);
  if f like '%r.dipendente = p.dipendente and r.anno%' then
    f := replace(f, 'r.dipendente = p.dipendente and r.anno', 'r.dipendente_id = p.dipendente_id and r.anno');
    execute f;
  end if;
end $$;
