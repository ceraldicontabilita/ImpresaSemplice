-- La stampa del lotto già registrato può essere richiesta esplicitamente anche per il banco.
create or replace function public.etichetta_registra(p_produzione bigint, p_copie integer default 1) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_p public.produzioni; v_tipo text; v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_copie is null or p_copie < 1 or p_copie > 100 then raise exception 'le copie vanno da 1 a 100'; end if;
  select * into v_p from public.produzioni where id = p_produzione for update;
  if not found then raise exception 'produzione inesistente'; end if;
  if v_p.stato <> 'registrata' then raise exception 'la produzione è annullata: nessuna etichetta'; end if;
  v_tipo := case when exists (select 1 from public.etichette_stampe where produzione_id = p_produzione) then 'ristampa' else 'stampa' end;
  insert into public.etichette_stampe (produzione_id, tipo, copie, operatore)
  values (p_produzione, v_tipo, p_copie, coalesce(auth.jwt()->>'email', 'sistema')) returning id into v_id;
  return jsonb_build_object('id', v_id, 'tipo', v_tipo, 'lotto', v_p.lotto_codice);
end $$;
