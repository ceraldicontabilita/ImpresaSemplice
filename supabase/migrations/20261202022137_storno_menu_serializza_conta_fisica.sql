CREATE OR REPLACE FUNCTION public.ordine_stato(p_id bigint, p_stato text, p_motivo text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 o public.menu_ordini;
 v_storno boolean := p_stato='storna_consegna';
 v_nuovo text := case when v_storno then 'annullato' else p_stato end;
 v_operatore text := coalesce(auth.jwt()->>'email','sistema');
 r record;
begin
 if not coalesce(public.ammesso(),false) then raise exception 'accesso non consentito'; end if;
 select * into o from public.menu_ordini where id=p_id for update;
 if not found then raise exception 'ordine inesistente'; end if;
 if v_nuovo is null or v_nuovo not in ('in_corso','pronto','completato','annullato') then raise exception 'stato non valido'; end if;
 if o.stato=v_nuovo then return o.stato; end if;
 if not ((not v_storno and o.stato='nuovo')
     or (not v_storno and o.stato='in_corso' and v_nuovo in ('pronto','completato','annullato'))
     or (not v_storno and o.stato='pronto' and v_nuovo in ('completato','annullato'))
     or (v_storno and o.stato='completato')) then
   raise exception 'da �%� non si passa a �%�',o.stato,p_stato;
 end if;
 if v_nuovo='annullato' and nullif(btrim(p_motivo),'') is null then raise exception 'serve il motivo dell''annullamento'; end if;
 if v_storno then
   if not exists(select 1 from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id where m.ordine_id=p_id) then
     raise exception 'La consegna precedente non ha movimenti di scorta da stornare.';
   end if;
   for r in select distinct p.ricetta_id,p.unita,c.data from public.banco_consumi c
       join public.menu_ordini_righe m on m.id=c.ordine_riga_id
       join public.banco_consumo_lotti l on l.consumo_id=c.id join public.produzioni p on p.id=l.produzione_id
       where m.ordine_id=p_id and c.annullato_il is null order by p.ricetta_id,p.unita,c.data
   loop
     if not pg_try_advisory_xact_lock(hashtext('banco_ricetta_'||r.ricetta_id::text)) then raise exception 'Banco in aggiornamento. Riprova lo storno.'; end if;
     if exists(select 1 from public.banco_vendite where data=r.data and ricetta_id=r.ricetta_id and unita=r.unita) then
       raise exception 'Giornata banco gi� chiusa. La chiusura va verificata prima di ripristinare i lotti.';
     end if;
   end loop;
   -- La conta fisica usa un lock di tabella anche quando non scrive un movimento.
   if exists(select 1 from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
     where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null) then
     begin
       lock table public.magazzino_movimenti in row exclusive mode nowait;
     exception when lock_not_available then
       raise exception 'Conta fisica in corso. Riprova lo storno.';
     end;
   end if;
   for r in select distinct mm.riga_id,ml.nome_nostro_id
     from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
     join public.magazzino_movimenti mm on mm.chiave=c.id and mm.tipo='scarico'
     left join public.magazzino_lotti ml on ml.riga_id=mm.riga_id
     where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null
     order by mm.riga_id,ml.nome_nostro_id
   loop
     if r.nome_nostro_id is not null and not pg_try_advisory_xact_lock(hashtext('magazzino_'||r.nome_nostro_id::text)) then
       raise exception 'Scorta in aggiornamento. Riprova lo storno.';
     end if;
     if not pg_try_advisory_xact_lock(hashtextextended('magazzino_riga/'||r.riga_id::text,0)) then
       raise exception 'Conta fisica in corso. Riprova lo storno.';
     end if;
   end loop;
   if exists(select 1 from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
       join public.magazzino_movimenti mm on mm.chiave=c.id and mm.tipo='scarico'
       join public.magazzino_conteggi f on f.riga_id=mm.riga_id and f.contato_il>=mm.creato_il
       where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null) then
     raise exception 'Scorta gi� ricontata dopo la consegna. Verifica prima la conta fisica per evitare un doppio rientro.';
   end if;
   insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore)
   select mm.riga_id,'storno',mm.quantita,mm.unita,'manuale','Storno consegna Menu',c.id,v_operatore
   from public.banco_consumi c join public.menu_ordini_righe m on m.id=c.ordine_riga_id
   join public.magazzino_movimenti mm on mm.chiave=c.id and mm.tipo='scarico'
   where m.ordine_id=p_id and c.esito='magazzino' and c.annullato_il is null;
   update public.banco_consumi c set annullato_il=now(),annullato_motivo=btrim(p_motivo)
   from public.menu_ordini_righe m where m.id=c.ordine_riga_id and m.ordine_id=p_id and c.annullato_il is null;
 end if;
 update public.menu_ordini set stato=v_nuovo,annullato_motivo=case when v_nuovo='annullato' then btrim(p_motivo) end,aggiornato_il=now() where id=p_id;
 insert into public.menu_ordini_storico(ordine_id,da,a,motivo,utente) values(p_id,o.stato,v_nuovo,nullif(btrim(p_motivo),''),v_operatore);
 return v_nuovo;
end $function$;
