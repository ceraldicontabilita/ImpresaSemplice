-- 0623: albero delle relazioni (titolare 22/11/2026: «l'albero è la regola e le pagine devono essere scritte così»).
-- Cinque tabelle legavano il dipendente per TESTO (nome). Ora hanno anche dipendente_id con chiave esterna verso dipendenti(id), scritta nell'albero.
-- Come si trova il dipendente: nome identico (una sola persona); oppure nome tagliato a 20+ caratteri (limite del lettore dei cedolini) se una sola
-- persona comincia così; più la conferma del titolare «RABUKKKANA MAGGONAGE KUSAL PRA = RABUKKANA MAGGONAGE KUSAL PRASANGA, stessa persona» (22/11/2026).
-- Dove nessuno corrisponde, dipendente_id resta vuoto: 7 ex dipendenti 2011-2020 non sono nell'anagrafica (da decidere col titolare, promemoria 114).
-- Le righe nuove compilano dipendente_id da sole (trigger). Il testo resta com'è: la sua riga nell'albero resta «per testo» finché le pagine non usano l'id.
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('partitario_stipendi', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna'),
  ('pagamenti_riferimenti', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna'),
  ('cedolini_storici_drive', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna'),
  ('prima_nota_excel_mensile', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna'),
  ('prima_nota_excel_pagamenti', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna')
on conflict do nothing;

alter table public.partitario_stipendi add column if not exists dipendente_id uuid references public.dipendenti(id);
alter table public.pagamenti_riferimenti add column if not exists dipendente_id uuid references public.dipendenti(id);
alter table public.cedolini_storici_drive add column if not exists dipendente_id uuid references public.dipendenti(id);
alter table public.prima_nota_excel_mensile add column if not exists dipendente_id uuid references public.dipendenti(id);
alter table public.prima_nota_excel_pagamenti add column if not exists dipendente_id uuid references public.dipendenti(id);

create or replace function public.dipendente_id_da_nome(p_nome text) returns uuid
language plpgsql stable security definer set search_path = public as $fn$
declare v_n integer; v_id uuid; v_t text := upper(trim(coalesce(p_nome, '')));
begin
  if v_t = '' then return null; end if;
  select count(*), min(id::text)::uuid into v_n, v_id from public.dipendenti where upper(trim(nominativo)) = v_t;
  if v_n = 1 then return v_id; end if;
  if v_n > 1 then return null; end if;
  if v_t = 'RABUKKKANA MAGGONAGE KUSAL PRA' then
    select id into v_id from public.dipendenti where upper(nominativo) = 'RABUKKANA MAGGONAGE KUSAL PRASANGA';
    return v_id;
  end if;
  if length(v_t) >= 20 then
    select count(*), min(id::text)::uuid into v_n, v_id from public.dipendenti where left(upper(nominativo), length(v_t)) = v_t;
    if v_n = 1 then return v_id; end if;
  end if;
  return null;
end $fn$;

create or replace function public.dipendente_id_compila() returns trigger
language plpgsql as $fn$
begin
  if new.dipendente_id is null and nullif(trim(new.dipendente), '') is not null then
    new.dipendente_id := public.dipendente_id_da_nome(new.dipendente);
  end if;
  return new;
end $fn$;

create trigger dipendente_id_compila before insert or update of dipendente on public.partitario_stipendi for each row execute function public.dipendente_id_compila();
create trigger dipendente_id_compila before insert or update of dipendente on public.pagamenti_riferimenti for each row execute function public.dipendente_id_compila();
create trigger dipendente_id_compila before insert or update of dipendente on public.cedolini_storici_drive for each row execute function public.dipendente_id_compila();
create trigger dipendente_id_compila before insert or update of dipendente on public.prima_nota_excel_mensile for each row execute function public.dipendente_id_compila();
create trigger dipendente_id_compila before insert or update of dipendente on public.prima_nota_excel_pagamenti for each row execute function public.dipendente_id_compila();

update public.partitario_stipendi set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.pagamenti_riferimenti set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.cedolini_storici_drive set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.prima_nota_excel_mensile set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
update public.prima_nota_excel_pagamenti set dipendente_id = public.dipendente_id_da_nome(dipendente) where dipendente_id is null and nullif(trim(dipendente), '') is not null;
