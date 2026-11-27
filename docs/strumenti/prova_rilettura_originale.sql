-- Provare in una singola transazione. Il campione si identifica con byte casuali e viene annullato.
begin;
do $prova$
declare
  originale uuid; r jsonb;
  campione bytea:=decode('504b0304','hex')||convert_to(gen_random_uuid()::text,'UTF8');
  v_posizione text:='collaudo-'||gen_random_uuid()::text;
begin
  insert into public.documenti(sha256,tipo,nome_file,mime,dimensione,esito_lettura)
    values(encode(sha256(campione),'hex'),'da_classificare','prova.xml','application/xml',length(campione),'errore')
    returning id into originale;
  insert into public.documenti_posizioni(documento_id,drive_id) values(originale,v_posizione);
  r:=public.carica_fattura_xml('prova.xml',encode(campione,'base64'),v_posizione);
  if r->>'esito' is distinct from 'conservato' or (r->>'documento_id')::uuid is distinct from originale
     or not exists(select from public.documenti where id=originale and mime='application/zip')
     then raise exception 'Rilettura del contenitore non conservata';end if;
  r:=public.carica_fattura_xml('prova.xml',encode(campione,'base64'),v_posizione);
  if r->>'esito' is distinct from 'gia_presente'
     or (select count(*) from public.documenti_posizioni where documento_id=originale and drive_id=v_posizione)<>1
     then raise exception 'Rilettura non idempotente';end if;
end $prova$;
rollback;
