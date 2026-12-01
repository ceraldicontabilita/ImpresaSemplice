-- La verifica degli allergeni appartiene alla composizione verificata.
-- Non si cambiano allergeni, tracce o fonti: una variazione richiede un nuovo riscontro.
-- Nessuna nuova tabella/colonna/FK: usa prodotti.ricetta_id già nell'albero.
create or replace function public.ricetta_composizione_invalida_allergeni()
returns trigger
language plpgsql security definer set search_path = ''
as $$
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
     set allergeni_confermati = false, aggiornato_il = clock_timestamp()
   where ricetta_id = precedente or ricetta_id = successiva;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace trigger ricetta_composizione_allergeni
after insert or update or delete on public.ricette_ingredienti
for each row execute function public.ricetta_composizione_invalida_allergeni();

create or replace function public.prodotto_ricetta_invalida_allergeni()
returns trigger
language plpgsql set search_path = ''
as $$
begin
  if new.ricetta_id is distinct from old.ricetta_id then
    new.allergeni_confermati := false;
    new.aggiornato_il := clock_timestamp();
  end if;
  return new;
end;
$$;

create or replace trigger prodotto_ricetta_allergeni
before update of ricetta_id on public.prodotti
for each row execute function public.prodotto_ricetta_invalida_allergeni();
