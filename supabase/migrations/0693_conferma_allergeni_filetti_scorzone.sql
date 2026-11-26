-- Conferma del titolare per la singola referenza ME.PA., fattura 167782 del 17/11/2026.
do $migrazione$
declare
  nome_canonico constant text := 'Filetti di scorzone d’arancia';
  nome_allegato constant text := 'FILETTI SCORZONE ARANCIA 6X60 FL*CT 4 KG';
  conferma constant text := 'Conferma del titolare, 26/11/2026 · ME.PA., fattura 167782 del 17/11/2026';
  identificativo uuid;
  dichiarazione public.lotti_dichiarazioni_allergeni%rowtype;
begin
  select * into strict dichiarazione
  from public.lotti_dichiarazioni_allergeni
  where nome_file = nome_allegato
  for update;

  if dichiarazione.righe_contiene <> 0
     or dichiarazione.righe_non_contiene <> 1
     or cardinality(dichiarazione.presenti) > 0 then
    raise exception 'Verificare la dichiarazione allergeni esistente per %', nome_allegato;
  end if;

  insert into public.nomi_nostri (nome, creato_da)
  values (nome_canonico, 'Conferma del titolare, 26/11/2026')
  on conflict (lower(btrim(nome))) do nothing;

  select id into strict identificativo
  from public.nomi_nostri
  where lower(btrim(nome)) = lower(btrim(nome_canonico));

  if dichiarazione.nome_nostro_id is not null
     and dichiarazione.nome_nostro_id <> identificativo then
    raise exception 'La referenza è già abbinata a un altro ingrediente';
  end if;

  update public.lotti_dichiarazioni_allergeni
  set nome_nostro_id = identificativo,
      metodo = 'conferma del titolare per referenza',
      fonte = conferma
  where nome_file = nome_allegato;
end;
$migrazione$;
