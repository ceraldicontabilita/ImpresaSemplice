CREATE OR REPLACE FUNCTION public.ricetta_composizione_invalida_allergeni()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare precedente uuid; successiva uuid;
begin
  if tg_op = 'UPDATE' then
    if (new.ricetta_id,new.testo,new.nome_nostro_id,new.quantita,new.unita)
       is not distinct from
       (old.ricetta_id,old.testo,old.nome_nostro_id,old.quantita,old.unita) then
      return new;
    end if;
  end if;
  if tg_op <> 'INSERT' then precedente := old.ricetta_id; end if;
  if tg_op <> 'DELETE' then successiva := new.ricetta_id; end if;
  -- Aggiorna anche una verifica già sospesa: una conferma aperta prima della
  -- modifica fallirà il controllo ottimistico aggiornato_il del writer Menu.
  update public.prodotti
     set ingredienti_libro = null, allergeni_confermati = false, aggiornato_il = clock_timestamp()
   where ricetta_id = precedente or ricetta_id = successiva;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$

