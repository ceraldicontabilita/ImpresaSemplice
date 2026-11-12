-- Accesso dell'albergatore con PIN: 5 errori bloccano l'accesso per 15 minuti.
create or replace function public.bb_alb_accedi(p_struttura uuid, p_pin text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare s public.bb_strutture%rowtype; v_token text; v_nuovi integer;
begin
  select * into s from public.bb_strutture where id = p_struttura for update;
  if not found or s.pin_hash is null then return jsonb_build_object('esito', 'accesso_negato'); end if;
  if s.pin_bloccato_fino is not null and s.pin_bloccato_fino > now() then
    return jsonb_build_object('esito', 'bloccato', 'fino', s.pin_bloccato_fino);
  end if;
  if extensions.crypt(coalesce(p_pin, ''), s.pin_hash) <> s.pin_hash then
    v_nuovi := s.pin_tentativi + 1;
    update public.bb_strutture
       set pin_tentativi = case when v_nuovi >= 5 then 0 else v_nuovi end,
           pin_bloccato_fino = case when v_nuovi >= 5 then now() + interval '15 minutes' else null end
     where id = s.id;
    return jsonb_build_object('esito', case when v_nuovi >= 5 then 'bloccato' else 'accesso_negato' end);
  end if;
  update public.bb_strutture set pin_tentativi = 0, pin_bloccato_fino = null where id = s.id;
  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.bb_sessioni (token_hash, struttura_id) values (encode(extensions.digest(v_token, 'sha256'), 'hex'), s.id);
  return jsonb_build_object('esito', 'ok', 'token', v_token, 'nome', s.nome);
end $$;
revoke all on function public.bb_alb_accedi(uuid, text) from public, anon, authenticated;
