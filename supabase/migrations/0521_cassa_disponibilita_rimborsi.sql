-- 0521: automatismo della data dei rimborsi di carte personali (regola del titolare 20/11/2026): la data è il giorno dopo il pagamento se in cassa c'è disponibilità, altrimenti il primo giorno successivo in cui c'è.
-- cassa_prima_data_disponibile(dal, importo): primo giorno >= «dal» in cui il saldo di cassa a fine giornata copre l'importo. Saldo dal 01/01/2026 = contanti dei corrispettivi + uscite/entrate della Prima nota cassa − contanti versati in banca (BPM «vers. contanti»).
-- rimborso_carte_personali_registra(persona, data, importo, nota): se la data è vuota usa il giorno dopo il pagamento più vecchio ancora da rimborsare e poi il primo giorno con disponibilità; se non c'è disponibilità fino a oggi si ferma con un errore (non inventa una data).
-- Nessun drop, nessuna cancellazione.
create or replace function public.cassa_prima_data_disponibile(p_dal date, p_importo numeric)
returns date language plpgsql stable security definer set search_path = '' as $$
declare v date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  with giorni as (select generate_series(date '2026-01-01', greatest(current_date, p_dal), interval '1 day')::date as d),
  inc as (select c.data as d, sum(c.pagato_contanti) as v from public.corrispettivi c where c.data >= date '2026-01-01' group by c.data),
  usc as (select p.data as d, sum(p.importo) as v from public.prima_nota p where p.registro = 'cassa' and p.annullato_il is null and p.data >= date '2026-01-01' group by p.data),
  ver as (select m.data_contabile as d, sum(m.importo) as v from public.movimenti_banca m
          where m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738' and m.descrizione ilike '%vers%contanti%' and m.data_contabile >= date '2026-01-01' group by m.data_contabile),
  x as (select g.d, sum(coalesce(i.v, 0) + coalesce(u.v, 0) - coalesce(b.v, 0)) over (order by g.d) as saldo
        from giorni g left join inc i on i.d = g.d left join usc u on u.d = g.d left join ver b on b.d = g.d)
  select min(d) into v from x where d >= p_dal and saldo >= p_importo;
  return v;
end $$;

create or replace function public.rimborso_carte_personali_registra(p_intestatario text, p_data date, p_importo numeric, p_nota text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_id bigint; v_data date := p_data; v_dal date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_importo is null or p_importo <= 0 then raise exception 'importo non valido'; end if;
  if v_data is null then
    select min(e.data) + 1 into v_dal from public.carte_personali_elenco e where e.intestatario = btrim(p_intestatario) and e.da_rimborsare > 0.004;
    if v_dal is null then raise exception 'nessun pagamento da rimborsare per %', p_intestatario; end if;
    v_data := public.cassa_prima_data_disponibile(v_dal, round(p_importo, 2));
    if v_data is null then raise exception 'nessuna disponibilità di cassa dal % fino a oggi: indicare una data', to_char(v_dal, 'DD/MM/YYYY'); end if;
  end if;
  insert into public.prima_nota (registro, data, importo, riferimento, metodo, esito, nota, fonte, categoria)
  values ('cassa', v_data, -round(p_importo, 2), '', 'contanti', 'dichiarato',
    'Rimborso carte personali a ' || btrim(p_intestatario) || coalesce(': ' || nullif(btrim(p_nota), ''), ''), 'rimborso carte personali', 'rimborso carte personali')
  returning id into v_id;
  perform public.carte_personali_abbina_rimborsi();
  return v_id;
end $$;
revoke all on function public.cassa_prima_data_disponibile(date, numeric) from public, anon;
grant execute on function public.cassa_prima_data_disponibile(date, numeric) to authenticated;
