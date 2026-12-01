CREATE OR REPLACE FUNCTION public.produzione_piano(p_ricetta uuid, p_quantita numeric, p_unita text, p_modalita text, p_data date, p_dosi_misurate numeric, p_scelte jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare r public.ricette%rowtype; dosi numeric; pezzi numeric; f numeric; apparecchio text; ing record; l record; sc jsonb;
  righe jsonb:='[]'; opzioni jsonb; prelievi jsonb; prenotati jsonb:='{}'; q numeric; disp numeric; resto numeric;
  dal date; lotti_precedenti boolean; cap numeric; prendi numeric; pref bigint; esito text; candidato boolean; base numeric; chiave text; piano jsonb; oggi date:=(now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if p_quantita is null or p_quantita<=0 or p_quantita<>round(p_quantita,3) or p_unita is null or p_unita not in ('kg','pz','l')
      or p_unita='pz' and p_quantita<>trunc(p_quantita) then raise exception 'Controlla quantità e unità della produzione'; end if;
  if p_modalita is null or p_modalita not in ('frigo','congelatore','abbattitore','ambiente') or p_data is null then raise exception 'Indica conservazione e data'; end if;
  if jsonb_typeof(p_scelte) is distinct from 'object' then raise exception 'Scelte ingredienti non valide'; end if;
  apparecchio:=p_scelte->>'__conservazione';
  if p_scelte ? '__conservazione' and (p_modalita not in ('frigo','congelatore') or coalesce(apparecchio,'') !~ '^(10|[1-9])$') then
    raise exception 'Scegli un frigo o un congelatore da 1 a 10';
  end if;
  select * into strict r from public.ricette where id=p_ricetta and not nascosta and coalesce(web_dati #>> '{ricettario_unico,consultazione}','false') <> 'true';
  if p_unita='l' and p_dosi_misurate is null then raise exception 'Indica la resa misurata in litri di una dose'; end if;
  if p_dosi_misurate is not null then
    if p_dosi_misurate<=0 or p_dosi_misurate>100000 then raise exception 'Indica le dosi effettivamente lavorate'; end if;
    dosi:=p_dosi_misurate/coalesce(nullif(r.dosi_base,0),1);
  else
    dosi:=public.produzione_dosi(p_ricetta,p_quantita,p_unita);
  end if;
  pezzi:=case when p_unita='pz' then p_quantita when p_unita='kg' and r.peso_pezzo_g>0 then p_quantita*1000/r.peso_pezzo_g else dosi*r.dosi_base*r.porzioni end;
  for ing in
    with v as (select x,public.unita_famiglia(x->>'unita') fam,public.unita_fattore(x->>'unita') fat
      from lotti_interno.distinta(r.id,dosi,pezzi) x),
    z as (select *,case when x->>'anomalia' is not null then x->>'anomalia'
      when (x->>'illimitato')::boolean or (x->>'nome_id' is null and x->>'testo' ~* '^\s*(acqua(\s+(tiepida|fredda|calda|bollente|fresca|del rubinetto|di rubinetto|q\.?b\.?))*|ghiaccio)\s*$') then 'saltato'
      when (x->>'q')::numeric is null or (x->>'q')::numeric<=0 then 'senza_quantita'
      when nullif(trim(x->>'unita'),'') is null then 'nessuna_unita'
      when fam is null or fat is null then 'non_convertibile'
      when x->>'nome_id' is null then 'senza_nome' else 'scaricato' end stato from v)
    select coalesce(x->>'nome_id',x->>'id',x->>'testo') identita,(x->>'nome_id')::uuid nome_id,
      max(x->>'nome') nome,string_agg(distinct x->>'testo',' + ' order by x->>'testo') testo,fam,stato,
      round(sum((x->>'q')::numeric*fat),3) richiesto,min((x->>'id')::bigint) primo
      from z group by 1,2,fam,stato order by primo nulls last,identita,fam,stato
  loop
    chiave:=ing.identita||'/'||coalesce(ing.fam,'-')||'/'||ing.stato;
    sc:=p_scelte->chiave; esito:=ing.stato; pref:=(sc->>'lotto')::bigint;
    q:=coalesce((sc->>'quantita')::numeric,ing.richiesto); disp:=0; prelievi:='[]'; opzioni:='[]'; candidato:=false;
    if sc is not null and (esito<>'scaricato' or q is null or q<=0 or q<>round(q,3)) then raise exception 'Quantità effettiva non valida per %',ing.testo; end if;
    dal:=null; lotti_precedenti:=false;
    if esito='scaricato' then
      dal:=(oggi-case when ing.nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then interval '1 month' else interval '3 months' end)::date;
      resto:=q;
      for l in select m.*,coalesce(public.lotto_base_documentata(m.descrizione,m.unita,ing.fam,m.conversione_documentata),
          lotti_interno.fattore_lotto(m.descrizione,m.unita,ing.fam,m.nome_nostro_id)) conv from public.magazzino_lotti m
        where m.nome_nostro_id=ing.nome_id and m.giacenza>0
        and m.data_fattura between dal and least(oggi,p_data)
        order by (m.riga_id=pref) desc nulls last,m.data_fattura,m.riga_id loop
        f:=(l.conv->>'base')::numeric;
        if l.conv->>'famiglia' is distinct from ing.fam or coalesce(f,0)<=0 then continue; end if;
        cap:=l.giacenza-coalesce((prenotati->>l.riga_id::text)::numeric,0);
        if cap<=0 then continue; end if;
        opzioni:=opzioni||jsonb_build_object('riga',l.riga_id,'fattura',l.numero,'data',l.data_fattura,
          'fornitore',l.fornitore,'descrizione',l.descrizione,'lotto',l.lotto_fornitore,'disponibile',cap*f);
        disp:=disp+cap*f;
        if pref=l.riga_id then candidato:=true; end if;
        if resto<=0 then continue; end if;
        prendi:=least(cap,round(resto/f,3));
        if prendi<=0 then continue; end if;
        base:=prendi*f;
        prelievi:=prelievi||jsonb_build_object('riga',l.riga_id,'quantita',prendi,'unita',l.unita,'base',base);
        resto:=resto-base;
      end loop;
      if pref is not null and not candidato then raise exception 'Il lotto scelto per % non è più disponibile. Ricalcola.',ing.testo; end if;
      if disp<q then
        esito:='insufficiente';
        select exists(select 1 from public.magazzino_lotti m where m.nome_nostro_id=ing.nome_id and m.giacenza>0 and m.data_fattura<dal) into lotti_precedenti;
      elsif abs(resto)>0.0005 or jsonb_array_length(prelievi)=0 then esito:='non_convertibile'; end if;
      if esito='scaricato' then
        for l in select x from jsonb_array_elements(prelievi) x loop
          prenotati:=jsonb_set(prenotati,array[l.x->>'riga'],to_jsonb(coalesce((prenotati->>(l.x->>'riga'))::numeric,0)+(l.x->>'quantita')::numeric));
        end loop;
      else prelievi:='[]'; end if;
    end if;
    righe:=righe||jsonb_build_object('chiave',chiave,'testo',ing.testo,'nome_nostro_id',ing.nome_id,'nome_nostro',ing.nome,
      'previsto_base',ing.richiesto,'richiesto_base',q,'famiglia',ing.fam,'disponibile_base',disp,'esito',esito,'modificabile',ing.stato='scaricato',
      'giorni',(select giorni from public.conservazione_durate where nome_nostro_id=ing.nome_id and modalita=p_modalita),
      'lotti',opzioni,'prelievi',prelievi,'dal',dal,'lotti_precedenti',lotti_precedenti);
  end loop;
  if jsonb_array_length(righe)=0 then raise exception 'La ricetta non contiene ingredienti'; end if;
  if exists(select 1 from jsonb_object_keys(p_scelte - '__conservazione') k where not exists(select 1 from jsonb_array_elements(righe) x where x->>'chiave'=k)) then raise exception 'La ricetta è cambiata. Riapri l’anteprima'; end if;
  piano:=jsonb_build_object('dosi',dosi,'ingredienti',righe,'scadenza',public.produzione_scadenza(righe,p_data));
  if apparecchio is not null then piano:=piano||jsonb_build_object('apparecchio',apparecchio::integer); end if;
  return piano||jsonb_build_object('impronta',md5(piano::text));
end $function$;

CREATE OR REPLACE FUNCTION public.lavagna_prendi(p_token text, p_voce bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d public.dipendenti; v public.lavagna_magazzino; fam text; base numeric; r jsonb; v_nota text := null;
begin
  d := public.magazzino_sessione(p_token);
  select * into v from public.lavagna_magazzino where id = p_voce for update;
  if not found or v.stato <> 'da_prendere' then return jsonb_build_object('esito', 'non_disponibile'); end if;
  if v.nome_nostro_id is not null then
    fam := public.unita_famiglia(v.unita); base := v.quantita * public.unita_fattore(v.unita);
    if fam is null or base is null or base <= 0 then
      return jsonb_build_object('esito','unita_non_valida','nota','Controlla quantità e unità della richiesta.');
    end if;
    lock table public.magazzino_movimenti in share row exclusive mode;
    r := public.magazzino_scarica_interna(v.nome_nostro_id, base, fam, 'Prelievo dalla lavagna', md5('lavagna/' || v.id::text)::uuid, d.nominativo);
    if coalesce(r->>'esito','') not in ('scaricato','gia_scaricato') then
      return r || jsonb_build_object('nota','Giacenza utilizzabile insufficiente. La richiesta resta da prendere.');
    end if;
  else v_nota := 'voce libera: nessuno scarico'; end if;
  update public.lavagna_magazzino set stato = 'preso', preso_da = d.nominativo, preso_da_id = d.id, preso_il = now(), nota = coalesce(v_nota, nota) where id = p_voce;
  return jsonb_build_object('esito', 'preso', 'nota', v_nota, 'nome', d.nominativo);
end $function$;

CREATE OR REPLACE FUNCTION public.lavagna_aggiungi(p_nome uuid, p_testo text, p_quantita numeric, p_unita text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_id bigint; v_t text := btrim(coalesce(p_testo, ''));
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_quantita is null or p_quantita <= 0 or public.unita_famiglia(p_unita) is null then
    raise exception 'Controlla quantità e unità';
  end if;
  if p_nome is not null then
    select nome into v_t from public.nomi_nostri where id = p_nome;
  end if;
  if coalesce(v_t,'') = '' then raise exception 'Scegli un ingrediente o scrivi un promemoria'; end if;
  insert into public.lavagna_magazzino (nome_nostro_id, testo, quantita, unita, creato_da) values (p_nome, v_t, p_quantita, p_unita, auth.jwt()->>'email') returning id into v_id;
  return v_id;
end $function$;

create or replace view public.ricette_ingredienti_nutrizione
with (security_invoker = true) as
SELECT i.ricetta_id,
    i.ordine,
    i.testo,
        CASE lower(btrim(COALESCE(i.unita, ''::text)))
            WHEN 'g'::text THEN nullif(i.quantita,0)
            WHEN 'kg'::text THEN nullif(i.quantita,0) * 1000::numeric
            ELSE NULL::numeric
        END AS grammi,
    v.id AS valore_id,
    v.nome AS valore_nome
   FROM public.ricette_ingredienti i
     LEFT JOIN public.nomi_nostri nn ON nn.id=i.nome_nostro_id
     LEFT JOIN LATERAL ( SELECT x.id,
            x.nome
           FROM public.valori_nutrizionali x
          WHERE x.kcal is not null AND (
            (nn.id is not null AND public.chiave_nome(nn.nome)=public.chiave_nome(x.nome))
            OR lower(btrim(i.testo)) = lower(btrim(x.nome))
            OR lower(btrim(i.testo)) = ANY (x.alias)
          )
          ORDER BY coalesce(public.chiave_nome(nn.nome)=public.chiave_nome(x.nome),false) DESC,
                   (lower(btrim(i.testo))=lower(btrim(x.nome))) DESC, x.da_confermare, x.id
         LIMIT 1) v ON true;

create or replace view public.ricette_nutrizione
with (security_invoker = true) as
WITH pesi AS (
         SELECT n.ricetta_id,
            sum(n.grammi) AS peso_totale_g,
            count(*) AS righe_totali,
            count(n.grammi) AS righe_pesate,
            sum(n.grammi) FILTER (WHERE n.valore_id IS NOT NULL) AS peso_coperto_g,
            sum(n.grammi * v.kcal / 100::numeric) AS kcal_dose,
            sum(n.grammi * v.grassi / 100::numeric) AS grassi_dose,
            sum(n.grammi * v.saturi / 100::numeric) AS saturi_dose,
            sum(n.grammi * v.carboidrati / 100::numeric) AS carboidrati_dose,
            sum(n.grammi * v.zuccheri / 100::numeric) AS zuccheri_dose,
            sum(n.grammi * v.fibre / 100::numeric) AS fibre_dose,
            sum(n.grammi * v.proteine / 100::numeric) AS proteine_dose,
            sum(n.grammi * v.sale / 100::numeric) AS sale_dose
           FROM ricette_ingredienti_nutrizione n
             LEFT JOIN valori_nutrizionali v ON v.id = n.valore_id
          GROUP BY n.ricetta_id
        )
 SELECT r.id AS ricetta_id,
    r.nome,
    r.semilavorato,
    r.nascosta,
    r.base_id IS NOT NULL AND r.extra_per = 'pezzo'::text AS e_variante,
    COALESCE(NULLIF(r.porzioni, 0), NULLIF(b.porzioni, 0)) AS pezzi_per_dose,
    round(p.peso_totale_g, 1) AS peso_totale_g,
    round(COALESCE(p.peso_coperto_g, 0::numeric), 1) AS peso_coperto_g,
        CASE
            WHEN p.peso_totale_g > 0::numeric THEN round(COALESCE(p.peso_coperto_g, 0::numeric) / p.peso_totale_g * 100::numeric, 0)
            ELSE NULL::numeric
        END AS copertura_pct,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.kcal_dose / p.peso_coperto_g * 100::numeric, 0)
            ELSE NULL::numeric
        END AS kcal_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.grassi_dose / p.peso_coperto_g * 100::numeric, 1)
            ELSE NULL::numeric
        END AS grassi_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.saturi_dose / p.peso_coperto_g * 100::numeric, 1)
            ELSE NULL::numeric
        END AS saturi_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.carboidrati_dose / p.peso_coperto_g * 100::numeric, 1)
            ELSE NULL::numeric
        END AS carboidrati_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.zuccheri_dose / p.peso_coperto_g * 100::numeric, 1)
            ELSE NULL::numeric
        END AS zuccheri_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.fibre_dose / p.peso_coperto_g * 100::numeric, 1)
            ELSE NULL::numeric
        END AS fibre_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.proteine_dose / p.peso_coperto_g * 100::numeric, 1)
            ELSE NULL::numeric
        END AS proteine_100g,
        CASE
            WHEN p.peso_coperto_g > 0::numeric THEN round(p.sale_dose / p.peso_coperto_g * 100::numeric, 2)
            ELSE NULL::numeric
        END AS sale_100g,
        CASE
            WHEN NOT (r.base_id IS NOT NULL AND r.extra_per = 'pezzo'::text) AND p.peso_coperto_g > 0::numeric AND COALESCE(NULLIF(r.porzioni, 0), NULLIF(b.porzioni, 0)) IS NOT NULL THEN round(p.kcal_dose / COALESCE(NULLIF(r.porzioni, 0), NULLIF(b.porzioni, 0))::numeric, 0)
            ELSE NULL::numeric
        END AS kcal_pezzo,
    COALESCE(p.righe_totali,0) AS righe_totali,
    COALESCE(p.righe_pesate,0) AS righe_pesate
   FROM ricette r
     LEFT JOIN ricette b ON b.id = r.base_id
     LEFT JOIN pesi p ON p.ricetta_id = r.id;

-- Trasferisce il legame al prodotto in vendita quando il titolo è univoco.
-- Mantiene identità, prezzi e impostazioni delle schede di vendita e conserva le schede nascoste.
do $$
declare coppia record;
begin
  lock table public.prodotti in share row exclusive mode;
  for coppia in
    with candidati as (
      select p.id as prodotto, r.id as ricetta, h.id as scheda_nascosta,
        count(*) over (partition by p.id) numero_ricette,
        count(*) over (partition by r.id) numero_prodotti
      from public.prodotti p
      join public.ricette r on public.chiave_nome(p.nome)=public.chiave_nome(r.web_dati#>>'{ricettario_unico,nome}')
      join public.prodotti h on h.ricetta_id=r.id
      where p.ricetta_id is null and p.visibilita in ('sempre','orario')
        and not r.nascosta and r.web_dati#>>'{ricettario_unico,consultazione}'='false'
    )
    select c.* from candidati c
    join public.prodotti p on p.id=c.prodotto
    join public.prodotti h on h.id=c.scheda_nascosta
    where p.nome in ('Babà', 'Brioche Classica', 'Caprese al Cioccolato', 'Caprese al limone', 'Cornetto ischitano', 'Crocche di patate', 'Fiocco di neve', 'Francesina con crema al Limone', 'Prussiana mignon', 'Sfogliatella Frolla', 'Tiramisù') and c.numero_ricette=1 and c.numero_prodotti=1
      and h.visibilita='nascosto' and h.prezzo_banco is null and h.prezzo_tavolo is null
      and not h.allergeni_confermati
      and not exists (select 1 from public.menu_ordini_righe a where a.prodotto_id=h.id)
      and not exists (select 1 from public.bb_voucher a where a.principale_id=h.id or a.bevanda_id=h.id)
      and not exists (select 1 from public.bb_offerte_prodotti a where a.prodotto_id=h.id)
      and not exists (select 1 from public.bb_asporto_righe a where a.prodotto_id=h.id)
      and not exists (select 1 from public.prodotti_nome_nostro a where a.prodotto_id=h.id)
  loop
    update public.prodotti set ricetta_id=null, origine='diretto', aggiornato_il=now()
    where id=coppia.scheda_nascosta;
    update public.prodotti set ricetta_id=coppia.ricetta, origine='ricetta', aggiornato_il=now()
    where id=coppia.prodotto;
  end loop;
end
$$;

-- La descrizione XML di questa referenza Laricogar identifica il prodotto.
-- Il suffisso rimane nell'originale e la migrazione non lo interpreta come lotto.
with corrispondenze as (
  select a.id, a.soggetto_id, a.chiave, n.id nome_id
  from public.articoli_fornitore a
  join public.soggetti s on s.id=a.soggetto_id
  join public.lotti_fornitori lf on lf.soggetto_id=s.id and lf.stato='merce'
  join public.nomi_nostri n on lower(btrim(n.nome))='fior di latte'
  where s.paese='IT' and regexp_replace(s.partita_iva,'^IT','','i')='11005861213'
    and a.chiave=public.lotti_chiave('FIOR DI LATTE 260627')
    and a.ultima_data >= date '2026-01-01' and a.stato='da_associare'
), decisione as (
  insert into public.lotti_decisioni_import
    (soggetto_id,chiave,descrizione_xml,nome_nostro_id,fonte,attiva)
  select soggetto_id,chiave,'FIOR DI LATTE 260627',nome_id,'Riscontro riga XML del 30/11/2026',true from corrispondenze
  on conflict (soggetto_id,chiave) do nothing
  returning soggetto_id,chiave,nome_nostro_id
)
update public.articoli_fornitore a
set nome_nostro_id=d.nome_nostro_id,stato='associato',deciso_da='Riscontro riga XML del 30/11/2026',deciso_il=now()
from decisione d where a.soggetto_id=d.soggetto_id and a.chiave=d.chiave and a.stato='da_associare';
