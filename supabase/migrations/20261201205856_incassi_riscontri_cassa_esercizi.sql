-- Incassi: relazioni esplicite con prove già contabilizzate, mai ricavi duplicati.
insert into public.albero_tabelle(tabella,ramo,ruolo,nota)
values ('incassi_riscontri','Prima nota e cassa','legame','Quote degli incassi Menu/B&B comprese in RT o banca; storico rettifiche') on conflict(tabella) do nothing;
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values
('incassi_riscontri','ordine_id','menu_ordini','id','chiave esterna','Origine Menu'),
('incassi_riscontri','ricarica_id','bb_ricariche','id','chiave esterna','Origine anticipo B&B'),
('incassi_riscontri','corrispettivo_id','corrispettivi','id','chiave esterna','Quota già nei corrispettivi'),
('incassi_riscontri','movimento_id','movimenti_banca','id','chiave esterna','Quota già nel libro banca')
on conflict do nothing;
alter table public.menu_ordini add column if not exists pagato_il timestamptz;
alter table public.menu_ordini add column if not exists incasso_data date;
insert into public.albero_tabelle(tabella,ramo,ruolo,nota) values('incassi_date_storico','Prima nota e cassa','copia di prova o storico','Data incasso verificata dal titolare e rettifiche') on conflict(tabella) do nothing;
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values('incassi_date_storico','ordine_id','menu_ordini','id','chiave esterna','Origine della data verificata') on conflict do nothing;
create table public.incassi_date_storico(id bigint generated always as identity primary key,ordine_id bigint not null references public.menu_ordini(id),data_precedente date,data_verificata date not null,motivo text not null,registrato_da text not null,creato_il timestamptz not null default now());
alter table public.incassi_date_storico enable row level security;
create policy lettura_ammessi on public.incassi_date_storico for select to authenticated using ((select public.ammesso()));
grant select on public.incassi_date_storico to authenticated;
create table if not exists public.incassi_riscontri(
 id bigint generated always as identity primary key,
 ordine_id bigint references public.menu_ordini(id),
 ricarica_id uuid references public.bb_ricariche(id),
 corrispettivo_id uuid references public.corrispettivi(id),
 movimento_id bigint references public.movimenti_banca(id),
 importo numeric(14,2) not null check(importo>0),
 riferimento text not null check(length(btrim(riferimento))>=3),
 creato_il timestamptz not null default now(),
 registrato_da text not null,
 annullato_il timestamptz, annullato_motivo text,
 check(num_nonnulls(ordine_id,ricarica_id)=1),
 check(num_nonnulls(corrispettivo_id,movimento_id)=1),
 check((annullato_il is null)=(annullato_motivo is null))
);
create index if not exists incassi_riscontri_ordine on public.incassi_riscontri(ordine_id) where annullato_il is null;
create index if not exists incassi_riscontri_ricarica on public.incassi_riscontri(ricarica_id) where annullato_il is null;
create index if not exists incassi_riscontri_rt on public.incassi_riscontri(corrispettivo_id) where annullato_il is null;
create index if not exists incassi_riscontri_banca on public.incassi_riscontri(movimento_id) where annullato_il is null;
alter table public.incassi_riscontri enable row level security;
create policy lettura_ammessi on public.incassi_riscontri for select to authenticated using ((select public.ammesso()));
grant select on public.incassi_riscontri to authenticated;

create or replace function public.incassi_origine_modificata() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if TG_TABLE_NAME='menu_ordini' then
   if TG_OP='INSERT' then
     if new.pagato then new.pagato_il:=now(); end if;
   else
     if new.pagato and not old.pagato then new.pagato_il:=now(); end if;
     if not new.pagato then new.pagato_il:=null; new.incasso_data:=null; end if;
     if (new.pagato,new.totale,new.metodo_pagamento,new.stato='annullato',new.incasso_data) is distinct from
        (old.pagato,old.totale,old.metodo_pagamento,old.stato='annullato',old.incasso_data) then
       update public.incassi_riscontri set annullato_il=now(),annullato_motivo='Origine Menu modificata: verificare nuovamente importo e prova' where ordine_id=new.id and annullato_il is null;
     end if;
   end if;
 else
   if (new.stato,new.importo_catturato,new.metodo,new.ambiente) is distinct from (old.stato,old.importo_catturato,old.metodo,old.ambiente) then
     update public.incassi_riscontri set annullato_il=now(),annullato_motivo='Ricarica modificata: verificare nuovamente importo e prova' where ricarica_id=new.id and annullato_il is null;
   end if;
 end if;
 return new;
end $$;
create trigger incassi_menu_origine before insert or update on public.menu_ordini for each row execute function public.incassi_origine_modificata();
create trigger incassi_bb_origine before update on public.bb_ricariche for each row execute function public.incassi_origine_modificata();

create or replace view public.incassi_operativi with(security_invoker=true) as
with origini as (
 select 'menu:'||o.id chiave,'Menu'::text origine,o.id ordine_id,null::uuid ricarica_id,
 o.incasso_data data,
 'Ordine #'||o.numero_giorno||' del '||to_char(o.giorno,'DD/MM/YYYY') descrizione,
 o.totale::numeric importo,o.metodo_pagamento metodo,
 case when o.stato='annullato' then 'Ordine annullato dopo il pagamento: verificare rimborso' when o.incasso_data is null then 'Data incasso da verificare' end anomalia
 from public.menu_ordini o where o.pagato
 union all
 select 'bb:'||r.id,'B&B',null::bigint,r.id,
 (w.creato_il at time zone 'Europe/Rome')::date,
 'Anticipo B&B · '||s.nome,r.importo_catturato,r.metodo,
 case when r.stato='rimborsata' then 'Ricarica rimborsata: verificare uscita separata' end
 from public.bb_ricariche r join public.bb_strutture s on s.id=r.struttura_id
 join public.bb_movimenti_wallet w on w.ricarica_id=r.id and w.tipo='ricarica'
 where r.ambiente='live' and r.stato in ('catturata','rimborsata') and r.importo_catturato>0
), quote as (
 select ordine_id,ricarica_id,sum(importo) importo,count(*) prove
 from public.incassi_riscontri where annullato_il is null group by ordine_id,ricarica_id
)
select o.*,coalesce(q.importo,0)::numeric(14,2) riscontrato,
 (o.importo-coalesce(q.importo,0))::numeric(14,2) da_riscontrare,
 case when o.anomalia is not null then 'da_verificare' when q.importo=o.importo then 'riscontrato' when coalesce(q.importo,0)>0 then 'parziale' else 'da_riscontrare' end stato
from origini o left join quote q on q.ordine_id=o.ordine_id or q.ricarica_id=o.ricarica_id;
grant select on public.incassi_operativi to authenticated;

create or replace function public.incasso_collega(p_ordine bigint,p_ricarica uuid,p_corrispettivo uuid,p_movimento bigint,p_importo numeric,p_riferimento text)
returns bigint language plpgsql security definer set search_path='' as $$
declare o record; c public.corrispettivi%rowtype; m public.movimenti_banca%rowtype; occupato numeric; capienza numeric; v_id bigint;
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if num_nonnulls(p_ordine,p_ricarica)<>1 or num_nonnulls(p_corrispettivo,p_movimento)<>1 then raise exception 'scegli una origine e una prova'; end if;
 if p_importo is null or p_importo::text in ('NaN','Infinity','-Infinity') or p_importo<=0 or p_importo<>round(p_importo,2) or length(btrim(coalesce(p_riferimento,'')))<3 then raise exception 'indica importo e riferimento documentale'; end if;
 -- Serializza la capienza condivisa e le rettifiche: nessun doppio aggancio concorrente.
 perform pg_advisory_xact_lock(hashtext('incassi_riscontri'));
 if p_ordine is not null then perform 1 from public.menu_ordini where id=p_ordine for update;
 else perform 1 from public.bb_ricariche where id=p_ricarica for update; end if;
 select * into o from public.incassi_operativi where ordine_id=p_ordine or ricarica_id=p_ricarica;
 if not found or o.anomalia is not null or o.data is null then raise exception 'incasso assente o con anomalia da risolvere'; end if;
 select id into v_id from public.incassi_riscontri where ordine_id is not distinct from p_ordine and ricarica_id is not distinct from p_ricarica
   and corrispettivo_id is not distinct from p_corrispettivo and movimento_id is not distinct from p_movimento and annullato_il is null;
 if found then
   if exists(select 1 from public.incassi_riscontri where id=v_id and importo=p_importo and riferimento=btrim(p_riferimento)) then return v_id; end if;
   raise exception 'prova già collegata: rettifica il collegamento prima di cambiare quota o riferimento';
 end if;
 if p_importo>o.da_riscontrare then raise exception 'quota superiore al residuo da riscontrare'; end if;
 if p_corrispettivo is not null then
   select * into c from public.corrispettivi where id=p_corrispettivo for update;
   if not found or c.data<>o.data then raise exception 'la chiusura RT deve essere del giorno effettivo dell’incasso'; end if;
   if o.metodo='contanti' then capienza:=public.contanti_effettivi(c);
   elsif o.metodo in ('pos','carta','satispay','paypal') then capienza:=c.pagato_elettronico;
   else raise exception 'metodo non compatibile con la chiusura RT'; end if;
   select coalesce(sum(r.importo),0) into occupato from public.incassi_riscontri r
   join public.incassi_operativi x on x.ordine_id=r.ordine_id or x.ricarica_id=r.ricarica_id
   where r.corrispettivo_id=p_corrispettivo and r.annullato_il is null and ((x.metodo='contanti')=(o.metodo='contanti'));
 else
   if o.metodo='contanti' then raise exception 'un versamento in banca non prova il singolo incasso in contanti: collega la chiusura RT'; end if;
   select * into m from public.movimenti_banca where id=p_movimento for update;
   if not found or m.importo<=0 or m.data_contabile<o.data then raise exception 'scegli un accredito bancario successivo o uguale alla data incasso'; end if;
   -- Un movimento già assegnato alla ricarica resta associabile solo alla stessa origine.
   if exists(select 1 from public.bb_ricariche r where r.movimento_id=m.id and r.id is distinct from p_ricarica) then raise exception 'accredito già collegato ad un’altra ricarica'; end if;
   capienza:=m.importo;
   select coalesce(sum(importo),0) into occupato from public.incassi_riscontri where movimento_id=p_movimento and annullato_il is null;
 end if;
 if p_importo>coalesce(capienza,0)-occupato then raise exception 'prova già impegnata o importo insufficiente'; end if;
 insert into public.incassi_riscontri(ordine_id,ricarica_id,corrispettivo_id,movimento_id,importo,riferimento,registrato_da)
 values(p_ordine,p_ricarica,p_corrispettivo,p_movimento,p_importo,btrim(p_riferimento),coalesce(auth.jwt()->>'email','titolare')) returning id into v_id;
 return v_id;
end $$;
create or replace function public.incasso_scollega(p_id bigint,p_motivo text) returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if length(btrim(coalesce(p_motivo,'')))<3 then raise exception 'indica il motivo della rettifica'; end if;
 perform pg_advisory_xact_lock(hashtext('incassi_riscontri'));
 update public.incassi_riscontri set annullato_il=now(),annullato_motivo=btrim(p_motivo) where id=p_id and annullato_il is null;
 if not found then raise exception 'riscontro già annullato o inesistente'; end if;
end $$;
grant execute on function public.incasso_collega(bigint,uuid,uuid,bigint,numeric,text),public.incasso_scollega(bigint,text) to authenticated;

-- I movimenti restano nelle fonti originarie. Il registro incassi documenta la relazione.
insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,tabelle,viste,pagine,associazione)
values('incassi_operativi','Tesoreria','Incassi Menu e anticipi B&B','Ordini pagati; ricariche live catturate e movimento wallet','Fonti operative e prova RT/banca','menu_ordini, bb_ricariche, bb_movimenti_wallet, incassi_riscontri, incassi_date_storico','incassi_operativi','Prima nota > Incassi operativi','Quote esplicite, senza duplicare corrispettivi o banca. Uso voucher non è incasso. Rettifiche storicizzate.')
on conflict(chiave) do update set tabelle=excluded.tabelle,viste=excluded.viste,pagine=excluded.pagine,associazione=excluded.associazione,aggiornato_il=now();

-- Esercizi separati: nessun riporto implicito, zero solo se dichiarato.
create or replace view public.prima_nota_cassa_libro with(security_invoker=true) as
 SELECT seq,
    data,
    tipo,
    fornitore,
    dettaglio,
    entrata,
    uscita,
    saldo,
    nota,
    esito
   FROM ( WITH r AS (
                 SELECT c.data,
                    1 AS ordine,
                    'corrispettivi'::text AS tipo,
                    NULL::text AS fornitore,
                    'Corrispettivi contanti'::text AS dettaglio,
                    sum(contanti_effettivi(c.*)) AS importo,
                    (0)::bigint AS chiave,
                    NULL::text AS nota,
                    NULL::text AS esito
                   FROM corrispettivi c
                  WHERE (c.data >= '2026-01-01'::date)
                  GROUP BY c.data
                 HAVING (sum(contanti_effettivi(c.*)) <> (0)::numeric)
                UNION ALL
                 SELECT p.data,
                    2,
                    'pagamento'::text AS text,
                    s.denominazione,
                    (('Fattura '::text || COALESCE(f.numero, '–'::text)) || COALESCE((' · '::text || p.metodo), ''::text)),
                    p.importo,
                    p.id,
                    p.nota,
                    p.esito
                   FROM ((prima_nota p
                     LEFT JOIN fatture f ON ((f.id = p.fattura_id)))
                     LEFT JOIN soggetti s ON ((s.id = f.soggetto_id)))
                  WHERE ((p.registro = 'cassa'::text) AND (p.annullato_il IS NULL) AND (p.data >= '2026-01-01'::date))
                UNION ALL
                 SELECT m.data_contabile,
                    3,
                    'versamento'::text AS text,
                    NULL::text AS text,
                    'Versamento in banca'::text AS text,
                    (- m.importo),
                    m.id,
                    "left"(m.descrizione, 160) AS "left",
                    NULL::text AS text
                   FROM movimenti_banca m
                  WHERE ((m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid) AND (m.descrizione ~~* '%vers%contanti%'::text) AND (m.data_contabile >= '2026-01-01'::date))
                )
         SELECT row_number() OVER (ORDER BY r.data, r.ordine, r.chiave) AS seq,
            r.data,
            r.tipo,
            r.fornitore,
            r.dettaglio,
            GREATEST(r.importo, (0)::numeric) AS entrata,
            GREATEST((- r.importo), (0)::numeric) AS uscita,
            (case when exists(select 1 from public.incassi_operativi io where io.metodo='contanti' and (io.stato<>'riscontrato') and (io.data is null or (extract(year from io.data)=extract(year from r.data) and io.data<=r.data))) then null
else (select ap.importo from public.cassa_riporti ap where ap.anno=extract(year from r.data)::int and ap.annullato_il is null)
 + sum(r.importo) OVER (PARTITION BY extract(year from r.data) ORDER BY r.data, r.ordine, r.chiave ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) end)::numeric(14,2) AS saldo,
            r.nota,
            r.esito
           FROM r) libro
  WHERE data >= '2026-01-01'::date;
create or replace view public.cassa_saldo_giornaliero with(security_invoker=true) as
 WITH giorni AS (
         SELECT (generate_series(('2026-01-01'::date)::timestamp with time zone, (CURRENT_DATE)::timestamp with time zone, '1 day'::interval))::date AS data
        ), inc AS (
         SELECT c.data,
            sum(contanti_effettivi(c.*)) AS v
           FROM corrispettivi c
          WHERE (c.data >= '2026-01-01'::date)
          GROUP BY c.data
        ), usc AS (
         SELECT p.data,
            sum(p.importo) AS v
           FROM prima_nota p
          WHERE ((p.registro = 'cassa'::text) AND (p.annullato_il IS NULL) AND (p.data >= '2026-01-01'::date))
          GROUP BY p.data
        ), ver AS (
         SELECT m.data_contabile AS data,
            sum(m.importo) AS v
           FROM movimenti_banca m
          WHERE ((m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid) AND (m.descrizione ~~* '%vers%contanti%'::text) AND (m.data_contabile >= '2026-01-01'::date))
          GROUP BY m.data_contabile
        ), base AS (
         SELECT g.data,
            COALESCE(i.v, (0)::numeric) AS contanti_incassati,
            COALESCE(u.v, (0)::numeric) AS movimenti_cassa,
            COALESCE(b_1.v, (0)::numeric) AS versato_in_banca
           FROM (((giorni g
             LEFT JOIN inc i ON ((i.data = g.data)))
             LEFT JOIN usc u ON ((u.data = g.data)))
             LEFT JOIN ver b_1 ON ((b_1.data = g.data)))
        )
 SELECT data,
    (contanti_incassati)::numeric(14,2) AS contanti_incassati,
    (movimenti_cassa)::numeric(14,2) AS movimenti_cassa,
    (versato_in_banca)::numeric(14,2) AS versato_in_banca,
    (case when exists(select 1 from public.incassi_operativi io where io.metodo='contanti' and io.stato<>'riscontrato' and (io.data is null or (extract(year from io.data)=extract(year from b.data) and io.data<=b.data))) then null
else (select ap.importo from public.cassa_riporti ap where ap.anno=extract(year from b.data)::int and ap.annullato_il is null)
 + sum(contanti_incassati+movimenti_cassa-versato_in_banca) over(partition by extract(year from b.data) order by b.data) end)::numeric(14,2) AS saldo
 FROM base b;
create or replace function public.cassa_riporto_imposta(p_anno integer,p_importo numeric,p_nota text default null)
returns bigint language plpgsql security definer set search_path='' as $$
declare v_id bigint;
begin
 if coalesce(auth.role(),'')='anon' or (coalesce(auth.role(),'')='authenticated' and not public.ammesso()) then raise exception 'non autorizzato'; end if;
 if p_anno is null or p_anno not between 2000 and 2100 or p_importo is null or p_importo::text in ('NaN','Infinity','-Infinity') then raise exception 'anno o importo non valido'; end if;
 if length(btrim(coalesce(p_nota,'')))<3 then raise exception 'indica la fonte del saldo iniziale verificato'; end if;
 perform pg_advisory_xact_lock(hashtext('cassa_riporto'),p_anno);
 update public.cassa_riporti set annullato_il=now(),annullato_motivo='sostituito da un nuovo valore verificato' where anno=p_anno and annullato_il is null;
 insert into public.cassa_riporti(anno,importo,nota) values(p_anno,round(p_importo,2),btrim(p_nota)) returning id into v_id;
 return v_id;
end $$;
create unique index if not exists incassi_riscontri_prova_unica on public.incassi_riscontri
 ((coalesce('menu:'||ordine_id::text,'bb:'||ricarica_id::text)),(coalesce('rt:'||corrispettivo_id::text,'banca:'||movimento_id::text))) where annullato_il is null;

-- La data di registrazione del flag non è la data effettiva dell’incasso.
create or replace function public.incasso_menu_data(p_ordine bigint,p_data date,p_motivo text) returns void language plpgsql security definer set search_path='' as $$
declare o public.menu_ordini%rowtype;
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if p_data is null or p_data<'2000-01-01'::date or p_data>(now() at time zone 'Europe/Rome')::date or length(btrim(coalesce(p_motivo,'')))<3 then raise exception 'indica data incasso reale e fonte del riscontro'; end if;
 perform pg_advisory_xact_lock(hashtext('incassi_riscontri'));
 select * into o from public.menu_ordini where id=p_ordine for update;
 if not found or not o.pagato then raise exception 'ordine non pagato'; end if;
 if o.incasso_data is not distinct from p_data then return; end if;
 insert into public.incassi_date_storico(ordine_id,data_precedente,data_verificata,motivo,registrato_da)
 values(o.id,o.incasso_data,p_data,btrim(p_motivo),coalesce(auth.jwt()->>'email','titolare'));
 update public.menu_ordini set incasso_data=p_data where id=o.id;
end $$;
grant execute on function public.incasso_menu_data(bigint,date,text) to authenticated;

create or replace function public.incassi_prova_modificata() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if TG_TABLE_NAME='corrispettivi' then
   if to_jsonb(new)-'creato_il' is distinct from to_jsonb(old)-'creato_il' then
     update public.incassi_riscontri set annullato_il=now(),annullato_motivo='Chiusura RT modificata: verificare nuovamente la prova' where corrispettivo_id=old.id and annullato_il is null;
   end if;
 elsif TG_TABLE_NAME='movimenti_banca' then
   if (new.data_contabile,new.importo,new.descrizione,new.conto_id) is distinct from (old.data_contabile,old.importo,old.descrizione,old.conto_id) then
     update public.incassi_riscontri set annullato_il=now(),annullato_motivo='Accredito bancario modificato: verificare nuovamente la prova' where movimento_id=old.id and annullato_il is null;
   end if;
 else
   if TG_OP='UPDATE' and to_jsonb(new) is not distinct from to_jsonb(old) then return new; end if;
   -- La funzione contanti_effettivi dipende anche dalle righe IVA dell’RT.
   -- Il lock della chiusura serializza modifiche IVA e nuove associazioni.
   if TG_OP<>'INSERT' then
     perform 1 from public.corrispettivi where id=old.corrispettivo_id for update;
     update public.incassi_riscontri set annullato_il=now(),annullato_motivo='Dettaglio IVA della chiusura modificato: verificare la prova' where corrispettivo_id=old.corrispettivo_id and annullato_il is null;
   end if;
   if TG_OP<>'DELETE' then
     perform 1 from public.corrispettivi where id=new.corrispettivo_id for update;
     update public.incassi_riscontri set annullato_il=now(),annullato_motivo='Dettaglio IVA della chiusura modificato: verificare la prova' where corrispettivo_id=new.corrispettivo_id and annullato_il is null;
   end if;
 end if;
 if TG_OP='DELETE' then return old; else return new; end if;
end $$;
create trigger incassi_prova_rt before update on public.corrispettivi for each row execute function public.incassi_prova_modificata();
create trigger incassi_prova_banca before update on public.movimenti_banca for each row execute function public.incassi_prova_modificata();
create trigger incassi_prova_iva before insert or update or delete on public.corrispettivi_iva for each row execute function public.incassi_prova_modificata();


-- Anche l'evento wallet determina l'origine e la data della ricarica.
-- Serializza sulla stessa ricarica bloccata da incasso_collega; blocca entrambe
-- le origini in ordine stabile quando un movimento viene riassegnato.
create or replace function public.incassi_wallet_modificato() returns trigger
language plpgsql security definer set search_path='' as $$
declare prima uuid; dopo uuid;
begin
 if TG_OP='UPDATE' and to_jsonb(new) is not distinct from to_jsonb(old) then return new; end if;
 if TG_OP<>'INSERT' and old.tipo='ricarica' then prima:=old.ricarica_id; end if;
 if TG_OP<>'DELETE' and new.tipo='ricarica' then dopo:=new.ricarica_id; end if;
 if prima is not null or dopo is not null then
   perform 1 from public.bb_ricariche where id=prima or id=dopo order by id for update;
   update public.incassi_riscontri
   set annullato_il=now(),annullato_motivo='Evento wallet modificato: verificare origine, data e prova della ricarica'
   where (ricarica_id=prima or ricarica_id=dopo) and annullato_il is null;
 end if;
 if TG_OP='DELETE' then return old; else return new; end if;
end $$;
create trigger incassi_prova_wallet before insert or update or delete on public.bb_movimenti_wallet
for each row execute function public.incassi_wallet_modificato();
