-- Test autosufficiente: nessun dato di collaudo viene confermato.
begin;
select pg_advisory_xact_lock(hashtext('ceraldi_lotti_web_v32'));
update public.impostazioni set valore=jsonb_build_object('versione',0,'dati',jsonb_build_object('recipes','[]'::jsonb,'lines','[]'::jsonb,'lots','[]'::jsonb))::text where chiave='lotti_web_v32_interfaccia';
do $$
declare s jsonb; a jsonb; res jsonb; source_row jsonb; rid uuid; invoice_line text; trace_uuid uuid:=gen_random_uuid(); production_uuid uuid:=gen_random_uuid(); n integer;
begin
 select id into rid from public.ricette order by id limit 1;
 select x into source_row from jsonb_array_elements(public.lotti_web_v32_fatture(0,200)->'righe') x where coalesce((x#>>'{fattura,nota_credito}')::boolean,false)=false and x#>>'{fattura,tipo_documento}' not in ('TD04','TD08') and (x->>'quantita')::numeric>0 and upper(coalesce(x->>'unita_misura','')) not in ('KG','KGM','G','GR') limit 1;
 invoice_line:=source_row->>'id';
 s:=jsonb_build_object('recipes',jsonb_build_array(jsonb_build_object('catalog',jsonb_build_object('id',rid))), 'lines','[]'::jsonb,'invoices','[]'::jsonb,'lots','[]'::jsonb,'consumptions','[]'::jsonb,'pieceMovements','[]'::jsonb,'verifiedReceipts','[]'::jsonb);
 res:=public.lotti_web_v32_salva(0,s,'COLLAUDO IN TRANSAZIONE ANNULLATA');
 if res->>'versione'<>'1' then raise exception 'Test prima scrittura fallito';end if;
 res:=public.lotti_web_v32_salva(0,s,'TEST');if res->>'conflitto'<>'true' then raise exception 'Test concorrenza fallito';end if;
 a:=jsonb_build_object('stockKey','impresa-riga:'||invoice_line,'sourceLineId',invoice_line,'quantity',2,'unit','kg','actualLot','TEST-NON-REALE','operator','TEST','evidence','Solo collaudo con rollback','checkedOn',(now() at time zone 'Europe/Rome')::date,'checkedAt',now(),'usedAtCheck',0,'nativeFactor',2,'nativeUnit','CF');
 s:=jsonb_set(s,'{verifiedReceipts}',jsonb_build_array(a));res:=public.lotti_web_v32_salva(1,s,'TEST');
 s:=jsonb_set(s,'{lots}',jsonb_build_array(jsonb_build_object('id',production_uuid,'recipeIndex',0,'plannedYieldKg',1,'storage','Temperatura ambiente','date',(now() at time zone 'Europe/Rome')::date,'expiry',(now() at time zone 'Europe/Rome')::date+1,'internalCode','TEST-WEB-'||production_uuid::text,'traceRecords',jsonb_build_array(jsonb_build_object('id',trace_uuid,'source','ImpresaSemplice','stockKey','impresa-riga:'||invoice_line,'erpSourceLineId',invoice_line,'quantityConsumed',1,'qtyUnit','kg','actualLot','TEST-NON-REALE','canonical','Ingrediente di prova')))));
 res:=public.lotti_web_v32_salva(2,s,'TEST');if res->>'produzioni_registrate'<>'1' then raise exception 'Test produzione fallito';end if;
 select count(*) into n from public.produzioni where request_id=production_uuid;if n<>1 then raise exception 'Produzione duplicata';end if;
 if (select quantita from public.lotti where web_chiave='impresa-riga:'||invoice_line)<>1 then raise exception 'Giacenza non aggiornata';end if;
 if (select quantita from public.magazzino_movimenti where chiave=trace_uuid)<>0.5 then raise exception 'Conversione confezione fallita';end if;
 if (select count(*) from public.magazzino_movimenti where chiave=trace_uuid)<>1 then raise exception 'Movimento mancante o duplicato';end if;
 res:=public.lotti_web_v32_salva(3,s,'TEST');if res->>'produzioni_registrate'<>'0' then raise exception 'Idempotenza produzione fallita';end if;
end $$;
select 'PASS: CAS, carico verificato, produzione normalizzata, movimento, idempotenza; tutto annullato dal rollback' as risultato;

rollback;
