insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione) values
 ('lotti_web_codici_prodotto','nome_nostro_id','nomi_nostri','id','chiave esterna');
alter table public.lotti_web_codici_prodotto add column nome_nostro_id uuid references public.nomi_nostri(id);
create function public.magazzino_tablet_barcode(p_token text,p_codice text,p_nome uuid default null,p_pezzi integer default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r public.lotti_web_codici_prodotto%rowtype; nome text;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'accesso non consentito'; end if;
 perform public.magazzino_sessione(p_token);
 if p_codice is null or p_codice !~ '^[[:alnum:]./+_-]{1,128}$' then raise exception 'Codice non valido'; end if;
 if p_nome is not null then
   if p_pezzi is null or p_pezzi not between 1 and 1000 then raise exception 'Pezzi della confezione non validi'; end if;
   select n.nome into strict nome from public.nomi_nostri n where n.id=p_nome;
   insert into public.lotti_web_codici_prodotto(codice,prodotto,pezzi,nome_nostro_id)
    values(p_codice,lower(nome),p_pezzi,p_nome) on conflict(codice) do nothing;
 end if;
 select * into r from public.lotti_web_codici_prodotto where codice=p_codice;
 if not found then return jsonb_build_object('esito','sconosciuto'); end if;
 if r.nome_nostro_id is null then return jsonb_build_object('esito','storico_da_verificare'); end if;
 if p_nome is not null and (p_nome<>r.nome_nostro_id or p_pezzi<>r.pezzi) then raise exception 'Codice già associato a un altro prodotto o formato'; end if;
 return jsonb_build_object('esito','ok','prodotto',r.nome_nostro_id,'pezzi',r.pezzi);
end $$;
revoke all on function public.magazzino_tablet_barcode(text,text,uuid,integer) from public,anon,authenticated;
grant execute on function public.magazzino_tablet_barcode(text,text,uuid,integer) to service_role;
alter table public.prodotti add column ingredienti_libro text;
create function public.libro_salva_composizione(p_id bigint,p_letto timestamptz,p_ingredienti text,p_fonte text,p_tracce text[]) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
 if nullif(trim(p_ingredienti),'') is null or nullif(trim(p_fonte),'') is null or p_tracce is null then raise exception 'Indica ingredienti, fonte e tracce'; end if;
 if exists(select from unnest(p_tracce) t where not exists(select from public.allergeni a where a.codice=t)) then raise exception 'Codice allergene sconosciuto'; end if;
 update public.prodotti set ingredienti_libro=btrim(p_ingredienti),allergeni_fonte=btrim(p_fonte),tracce=p_tracce,
 allergeni_confermati=case when ingredienti_libro is distinct from btrim(p_ingredienti) or tracce is distinct from p_tracce then false else allergeni_confermati end,aggiornato_il=clock_timestamp()
 where id=p_id and aggiornato_il=p_letto;
 if not found then raise exception 'La scheda è cambiata. Riaprila.'; end if;
end $$;
revoke all on function public.libro_salva_composizione(bigint,timestamptz,text,text,text[]) from public,anon;
grant execute on function public.libro_salva_composizione(bigint,timestamptz,text,text,text[]) to authenticated;
