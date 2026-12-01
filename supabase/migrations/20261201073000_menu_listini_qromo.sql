-- La lettura espone solo l'esito Qromo dei prodotti al gestionale autenticato.
insert into public.albero_tabelle(tabella,ramo,ruolo,nota)
values ('menu_importazioni_listini','Menu e vendita','copia di prova o storico','Righe originali dei listini, associazioni e prezzi precedenti.')
on conflict (tabella) do nothing;

create table if not exists public.menu_importazioni_listini (
 id bigint generated always as identity primary key,
 origine text not null,
 impronta text not null,
 importata_il timestamptz not null default now(),
 righe jsonb not null check (jsonb_typeof(righe)='array'),
 esiti jsonb not null check (jsonb_typeof(esiti)='array'),
 unique(origine,impronta)
);
alter table public.menu_importazioni_listini enable row level security;

create or replace function public.menu_importati_qromo()
returns table(prodotto_id bigint, esito text)
language plpgsql stable security definer set search_path to ''
as $funzione$
begin
 if not public.ammesso() then raise insufficient_privilege; end if;
 return query
 select distinct on (p.id) p.id, voce->>'risultato'
 from public.menu_importazioni_listini i
 cross join lateral jsonb_array_elements(i.esiti) voce
 join public.prodotti p on p.id=(voce->>'prodotto')::bigint
 where i.origine='Qromo'
 order by p.id,i.id desc;
end;
$funzione$;
grant execute on function public.menu_importati_qromo() to authenticated;
