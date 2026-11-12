-- B&B: i pagamenti dai link SumUp fissi o liberi si assegnano da soli alla struttura indicata nella DESCRIZIONE del link
-- («Ricarica colazioni – <nome struttura>»). La descrizione la scrive il titolare nel link: chi paga non può cambiarla (le note e il nome
-- di chi paga sono campi a parte e non contano). Si accredita solo se il nome corrisponde a UNA struttura, il pagamento è riuscito in euro
-- e l'importo è tra i limiti; altrimenti resta in «da assegnare» (vista sumup_ricariche_da_assegnare).
insert into public.bb_strutture (nome) select 'Hotel Enzo' where not exists (select 1 from public.bb_strutture where lower(nome) = 'hotel enzo');

create or replace function public.bb_ricariche_da_link()
returns table (assegnate integer, da_vedere integer)
language plpgsql security definer set search_path = '' as $$
declare t record; v_nome text; v_n integer; v_s uuid; v_ok integer := 0; v_no integer := 0; v_min numeric; v_max numeric;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  for t in select * from public.sumup_ricariche_da_assegnare s
           join lateral (select x.dati->>'product_summary' as descr from public.sumup_transazioni x where x.codice = s.codice) d on true
           where d.descr ~* '^\s*ricarica colazioni\s*[–—-]\s*.+' loop
    v_nome := lower(regexp_replace(btrim((regexp_match(t.descr, '^\s*ricarica colazioni\s*[–—-]\s*(.+?)\s*$', 'i'))[1]), '\s+', ' ', 'g'));
    select count(*), min(id::text)::uuid into v_n, v_s from public.bb_strutture where lower(regexp_replace(btrim(nome), '\s+', ' ', 'g')) = v_nome;
    if v_n <> 1 or t.importo < v_min or t.importo > v_max then v_no := v_no + 1; continue; end if;
    begin
      insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente, stato, sumup_codice, importo_catturato, valuta, registrata_da, nota)
      values (v_s, t.importo, 'carta', 'live', 'catturata', t.codice, t.importo, 'EUR', 'link SumUp', 'link di pagamento «' || t.descr || '», assegnato in automatico');
      insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo)
      select v_s, r.id, 'ricarica', t.importo from public.bb_ricariche r where r.sumup_codice = t.codice;
      v_ok := v_ok + 1;
    exception when unique_violation then v_no := v_no + 1;
    end;
  end loop;
  return query select v_ok, v_no;
end $$;
revoke all on function public.bb_ricariche_da_link() from public, anon, authenticated;
select cron.schedule('bb-ricariche-link', '*/15 * * * *', $$select * from public.bb_ricariche_da_link()$$);
