-- Prelievo nella UM di fattura; solo il calcolo usa grammi, millilitri o pezzi.
create or replace function lotti_interno.fattore_lotto(descr text, unita text, famiglia text, nome_id uuid)
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare u text:=case when upper(trim(unita))='CARTONI' then 'CT' else unita end; conv jsonb; misura text[];
  fatt numeric; massa numeric; volume numeric; pezzi numeric; c public.nomi_nostri_conversioni%rowtype;
begin
  conv:=public.lotto_base(descr,u,famiglia);
  if conv is not null then return conv; end if;
  if famiglia not in ('massa','volume','pezzi') then return null; end if;
  if public.unita_famiglia(u)='pezzi' then
    -- Peso singolo esplicito a fine descrizione. Esclude multipli, frazioni, intervalli e altre cifre.
    misura:=regexp_match(upper(replace(descr,',','.')), '^[^0-9/×]*[^A-Z0-9/×](KG|GR|G|ML|CL|LT|L)[.]?\s*([0-9]+(?:[.][0-9]+)?)\s*$');
    if misura is null then
      misura:=regexp_match(upper(replace(descr,',','.')), '^[^0-9/×]*[^A-Z0-9/×]([0-9]+(?:[.][0-9]+)?)\s*(KG|GR|G|ML|CL|LT|L)\s*$');
      if misura is not null then misura:=array[misura[2],misura[1]]; end if;
    end if;
    if misura is not null and descr !~* '(\m(X|CT|KAR|CARTONI?|CONF|CF)\M|[-/×]\s*[0-9]|\mLOTTO\M)' then
      fatt:=misura[2]::numeric*public.unita_fattore(misura[1]);
      if fatt>0 then
        if public.unita_famiglia(misura[1])='massa' then massa:=fatt; else volume:=fatt; end if;
        if famiglia=public.unita_famiglia(misura[1]) then return jsonb_build_object('famiglia',famiglia,'base',fatt); end if;
      end if;
    end if;
  end if;
  select * into c from public.nomi_nostri_conversioni where nome_nostro_id=nome_id and stato='confermato';
  if not found then return null; end if;
  massa:=coalesce(massa,(public.lotto_base(descr,u,'massa')->>'base')::numeric);
  volume:=coalesce(volume,(public.lotto_base(descr,u,'volume')->>'base')::numeric);
  pezzi:=(public.lotto_base(descr,u,'pezzi')->>'base')::numeric;
  fatt:=case famiglia
    when 'massa' then coalesce(volume*c.g_per_litro/1000,pezzi*c.g_per_pezzo)
    when 'volume' then massa*1000/nullif(c.g_per_litro,0)
    when 'pezzi' then massa/nullif(c.g_per_pezzo,0) end;
  if fatt>0 then return jsonb_build_object('famiglia',famiglia,'base',fatt); end if;
  return null;
end $$;

-- Sostituisce il solo punto di conversione nel piano verificato e usato dalla conferma.
do $aggiorna$
declare sorgente text; prima text:='public.lotto_base(m.descrizione,m.unita,ing.fam)';
  dopo text:='lotti_interno.fattore_lotto(m.descrizione,m.unita,ing.fam,m.nome_nostro_id)';
begin
  sorgente:=pg_get_functiondef('public.produzione_piano(uuid,numeric,text,text,date,numeric,jsonb)'::regprocedure);
  if position(dopo in sorgente)>0 then return; end if;
  if (length(sorgente)-length(replace(sorgente,prima,'')))<>length(prima) then raise exception 'Controllare il punto di conversione di produzione_piano'; end if;
  execute replace(sorgente,prima,dopo);
end $aggiorna$;
