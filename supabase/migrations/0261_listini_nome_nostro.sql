-- 0261: collegamento dei listini dei fornitori al «nome nostro» degli ingredienti (17/11/2026).
-- Regole: il collegamento è una PROPOSTA («proposto») finché il titolare non la conferma («confermato»): l'IA propone, non scrive fatti.
-- Solo ingredienti chiari. Esclusi di proposito: prodotti finiti con l'ingrediente nel nome (cornetti alla nocciola, succhi all'ananas,
-- liquori al cacao o alla menta, tovaglioli «aglio» ecc.), lievito chimico, creme e farcite, surrogati.
-- prezzo_base = prezzo per unità di misura base (kg, l, pz), ricavato dal prezzo di listino e dalla confezione scritta nella descrizione;
-- vuoto se la confezione non è chiara. Prezzi INDICATIVI: la ricetta li usa solo se manca un prezzo di fattura e lo segna «da listino».
-- Nessuna parola di cancellazione.

alter table public.listini_righe add column if not exists nome_nostro_id uuid references public.nomi_nostri(id);
alter table public.listini_righe add column if not exists nome_nostro_stato text check (nome_nostro_stato in ('proposto', 'confermato'));
alter table public.listini_righe add column if not exists prezzo_base numeric;
alter table public.listini_righe add column if not exists unita_base text check (unita_base in ('kg', 'l', 'pz'));
alter table public.listini_righe add column if not exists base_nota text;
create index if not exists listini_righe_nome_nostro on public.listini_righe (nome_nostro_id) where nome_nostro_id is not null;

with regole(fk, pattern, nome, divisore, unita, nota) as (values
  (null, 'STRUTTO RAFFINATO UNIGRA KG.25', 'Strutto', 1, 'kg', 'prezzo per kg'),
  (null, 'STRUTTO RAFFINATO I B VERDE', 'Strutto', 1, 'kg', 'prezzo per kg'),
  (null, 'STRUTTO PAPILLON EXTRA IN SECCHIO DA KG 15', 'Strutto', 1, 'kg', 'prezzo per kg'),
  (null, 'FARINA 00 CAPUTO RINFORZ.KG.25', 'Farina 00', 1, 'kg', 'unità d''ordine CF ma il prezzo è per kg (sacco da 25 kg)'),
  (null, 'FARINA 0/MAN. CAPUTO DA KG.25', 'farina 0', 1, 'kg', 'prezzo per kg'),
  (null, 'LIEVITO DI BIRRA PER PANIFICAZIONE', 'Lievito', 1, 'kg', 'prezzo per kg'),
  (null, 'LIEVITO X PANIFIC. G.500X5X4', 'Lievito', 0.5, 'kg', 'prezzo per panetto da 500 g'),
  (null, 'MIELE MILLEFIORI CONTENITORE KG 10', 'Miele', 1, 'kg', 'prezzo per kg'),
  (null, 'MIELE MILLEFIORI ITALIANO DA KG 9', 'Miele', 1, 'kg', 'prezzo per kg'),
  (null, 'RICOTTA ZUCCHERATA', 'ricotta zuccherata', 1, 'kg', 'prezzo per kg'),
  (null, 'PANNA TENUTAPIU%DA LT 1%', 'Panna', 1, 'l', 'prezzo per litro'),
  (null, 'MARGARINA WIENER BACK KG.2,5X4', 'Margarina', 1, 'kg', 'prezzo per kg'),
  (null, 'MARG WIENER PLUNDERPLAT KG.2X5', 'Margarina', 1, 'kg', 'prezzo per kg'),
  (null, 'MARGAR WIENERCREME DA KG.2,5X4', 'Margarina', 1, 'kg', 'prezzo per kg'),
  (null, 'OLIO EXTRAVERGINE OLIVA L.5', 'Olio extravergine', 5, 'l', 'prezzo per latta da 5 litri'),
  (null, 'ZUCCHERO A VELO IMPALPABILE DA 5 KG', 'Zucchero a velo', 1, 'kg', 'prezzo per kg'),
  (null, 'GRANO COTTO CONFEZIONE DA 6 X 2000 GR', 'Grano cotto', null, null, 'confezione non chiara: prezzo base non calcolato'),
  (null, 'EUROVO UOVA SFUSE L IN GUSCIO IN CASSA DA PZ 180%', 'Uova', 180, 'pz', 'prezzo per cassa da 180 uova'),
  (null, 'BASE PASTA DI MANDORLE MO ORO CONFEZIONE DA KG 12,5', 'Pasta di mandorla', 1, 'kg', 'prezzo per kg'),
  ('saima', 'CREMA RIO GRAN TRADIZIONE NOCCIOLA DA KG 13', 'Crema alla nocciola', 1, 'kg', 'prezzo per kg'),
  ('rondinella', 'CREMA RIO GRAN TRADIZIONE NOCCIOLA DA KG 13', 'Crema alla nocciola', 13, 'kg', 'prezzo per confezione da 13 kg'),
  (null, 'CACAO DA 1 KG ROSSO BRUNO 22/24 CORPO PIENO VAN HOUTEN', 'cacao', 1, 'kg', 'prezzo per kg'),
  (null, 'POMODORINI CASARECCIA KG.3X6', 'Pomodorini', 18, 'kg', 'prezzo per cartone da 6 lattine da 3 kg'),
  (null, 'FUNGHI CHAMP D%AMICO KG.3X6', 'funghi', null, null, 'confezione non chiara: prezzo base non calcolato'),
  (null, 'PAN CARRE%TRAMEZZINI 10 FETTE', 'pan carrè', 1, 'kg', 'confezione da 1 kg'),
  (null, 'ALBERTI STREGA LIQUORE CL100', 'Strega', 1, 'l', 'bottiglia da 100 cl')
)
update public.listini_righe l
   set nome_nostro_id = n.id, nome_nostro_stato = 'proposto',
       prezzo_base = case when r.divisore is not null then round(l.prezzo / r.divisore, 4) end,
       unita_base = r.unita, base_nota = r.nota
  from regole r
  join public.nomi_nostri n on lower(n.nome) = lower(r.nome)
  join public.listini_fornitori f on r.fk is null or f.fornitore_key = r.fk
 where l.listino_id = f.id and l.descrizione ilike r.pattern and l.nome_nostro_id is null;

-- Funzione per collegare, confermare o togliere un collegamento dalla pagina Listini fornitori.
create or replace function public.listino_collega(p_riga bigint, p_nome uuid, p_stato text default 'confermato', p_prezzo_base numeric default null, p_unita_base text default null)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_nome is null then
    update public.listini_righe set nome_nostro_id = null, nome_nostro_stato = null where id = p_riga;
    return;
  end if;
  if p_stato not in ('proposto', 'confermato') then raise exception 'stato non valido'; end if;
  if p_unita_base is not null and p_unita_base not in ('kg', 'l', 'pz') then raise exception 'unità non valida'; end if;
  update public.listini_righe
     set nome_nostro_id = p_nome, nome_nostro_stato = p_stato,
         prezzo_base = coalesce(p_prezzo_base, prezzo_base), unita_base = coalesce(p_unita_base, unita_base),
         base_nota = case when p_prezzo_base is not null then 'inserito a mano' else base_nota end
   where id = p_riga;
end $function$;

create or replace view public.listini_elenco with (security_invoker = true) as
select r.id, f.id as listino_id, f.fornitore, f.fornitore_key, f.partita_iva, f.data_listino, f.stato, f.fonte,
       s.id as soggetto_id, r.codice, r.descrizione, r.prezzo, r.unita_ordine, r.categoria, r.sottocategoria, r.iva_pct, r.dati,
       r.nome_nostro_id, nn.nome as nome_nostro, r.nome_nostro_stato, r.prezzo_base, r.unita_base, r.base_nota
  from public.listini_righe r
  join public.listini_fornitori f on f.id = r.listino_id
  left join public.soggetti s on nullif(f.partita_iva, '') is not null and s.partita_iva = f.partita_iva
  left join public.nomi_nostri nn on nn.id = r.nome_nostro_id;

-- Costo delle ricette: se manca il prezzo di fattura di un «nome nostro» si usa la media dei prezzi di listino collegati (indicativi), segnati «ok da listino».
create or replace view public.ricette_ingredienti_costo with (security_invoker = true) as
with prezzo as (
  select distinct on (nome_nostro_id)
         nome_nostro_id, prezzo_confronto, unita_confronto, data_fattura
    from public.ordini_prezzi_ultimi
   where nome_nostro_id is not null and prezzo_confronto is not null and unita_confronto is not null
   order by nome_nostro_id, data_fattura desc nulls last
), listino as (
  select nome_nostro_id, unita_base, round(avg(prezzo_base), 4) as prezzo_base
    from public.listini_righe
   where nome_nostro_id is not null and prezzo_base is not null and unita_base is not null
   group by nome_nostro_id, unita_base
), conv as (
  select i.ricetta_id, i.ordine, i.testo, i.nome_nostro_id, i.quantita, i.unita,
         case lower(coalesce(i.unita, ''))
           when 'g' then 'kg' when 'kg' then 'kg'
           when 'ml' then 'l'  when 'l' then 'l'
           when 'pz' then 'pz'
         end as unita_base,
         case lower(coalesce(i.unita, ''))
           when 'g' then i.quantita / 1000.0 when 'kg' then i.quantita
           when 'ml' then i.quantita / 1000.0 when 'l' then i.quantita
           when 'pz' then i.quantita
         end as quantita_base
    from public.ricette_ingredienti i
)
select c.ricetta_id, c.ordine, c.testo, c.nome_nostro_id, c.quantita, c.unita,
       coalesce(p.prezzo_confronto, l.prezzo_base) as prezzo_confronto,
       coalesce(p.unita_confronto, '€/' || l.unita_base) as unita_confronto,
       p.data_fattura as prezzo_del,
       case
         when c.nome_nostro_id is null then 'senza nome nostro'
         when c.quantita is null or lower(coalesce(c.unita, '')) in ('', 'q.b', 'q.b.', 'qb', 'pizzico') then 'quantità non valorizzabile'
         when p.nome_nostro_id is null and l.nome_nostro_id is null then 'senza prezzo'
         when c.unita_base is null then 'unità non misurabile'
         when p.nome_nostro_id is not null and c.unita_base <> replace(p.unita_confronto, '€/', '') then 'unità incompatibile'
         when p.nome_nostro_id is null and l.nome_nostro_id is not null and c.unita_base <> l.unita_base then 'unità incompatibile'
         when p.nome_nostro_id is null then 'ok da listino'
         else 'ok'
       end as stato,
       case
         when c.nome_nostro_id is not null and c.quantita is not null and c.unita_base is not null
              and p.nome_nostro_id is not null and c.unita_base = replace(p.unita_confronto, '€/', '')
           then round(c.quantita_base * p.prezzo_confronto, 4)
         when c.nome_nostro_id is not null and c.quantita is not null and c.unita_base is not null
              and p.nome_nostro_id is null and l.nome_nostro_id is not null and c.unita_base = l.unita_base
           then round(c.quantita_base * l.prezzo_base, 4)
       end as costo,
       case when p.nome_nostro_id is not null then 'fattura' when l.nome_nostro_id is not null then 'listino' end as fonte_prezzo
  from conv c
  left join prezzo p on p.nome_nostro_id = c.nome_nostro_id
  left join listino l on l.nome_nostro_id = c.nome_nostro_id and l.unita_base = c.unita_base;

create or replace view public.ricette_costi with (security_invoker = true) as
with dir as (
  select ricetta_id, count(*) as n_tot, count(*) filter (where stato in ('ok', 'ok da listino')) as n_ok,
         coalesce(sum(costo) filter (where stato in ('ok', 'ok da listino')), 0) as costo,
         count(*) filter (where stato = 'senza nome nostro') as n_senza_nome,
         count(*) filter (where stato = 'senza prezzo') as n_senza_prezzo,
         count(*) filter (where stato in ('unità incompatibile', 'unità non misurabile', 'quantità non valorizzabile')) as n_altro
    from public.ricette_ingredienti_costo group by ricetta_id
), comp as (
  select rb.ricetta_id,
         coalesce(sum(d.costo * rb.quantita) filter (where rb.unita = 'dose'), 0) as costo_dose,
         count(*) filter (where rb.unita <> 'dose' or d.n_tot is null or d.n_ok < d.n_tot) as n_non_ok
    from public.ricette_basi rb left join dir d on d.ricetta_id = rb.base_id
   group by rb.ricetta_id
)
select r.id as ricetta_id, r.nome, r.semilavorato, r.nascosta, b.nome as base_nome,
       coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0)) as pezzi_per_dose,
       r.peso_pezzo_g,
       coalesce(d.n_tot, 0) as ingredienti_totali, coalesce(d.n_ok, 0) as ingredienti_valorizzati,
       coalesce(d.n_senza_nome, 0) as senza_nome_nostro, coalesce(d.n_senza_prezzo, 0) as senza_prezzo, coalesce(d.n_altro, 0) as non_valorizzabili,
       (r.base_id is not null and r.extra_per = 'pezzo') as e_variante,
       round(case when r.base_id is not null and r.extra_per = 'pezzo' then coalesce(db.costo, 0)
                  else coalesce(d.costo, 0) + coalesce(c.costo_dose, 0) end, 4) as costo_dose,
       round(case
               when coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0)) is null then null
               when r.base_id is not null and r.extra_per = 'pezzo'
                 then coalesce(db.costo, 0) / coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0)) + coalesce(d.costo, 0)
               else (coalesce(d.costo, 0) + coalesce(c.costo_dose, 0)) / coalesce(nullif(r.porzioni, 0), nullif(b.porzioni, 0))
             end, 4) as costo_pezzo,
       (coalesce(r.bagna_pezzo_g, b.bagna_pezzo_g) is not null) as bagna_non_conteggiata,
       (coalesce(d.n_tot, 0) + coalesce(db.n_tot, 0) > 0
        and coalesce(d.n_ok, 0) = coalesce(d.n_tot, 0)
        and (r.base_id is null or r.extra_per <> 'pezzo' or (db.n_tot > 0 and db.n_ok = db.n_tot))
        and coalesce(c.n_non_ok, 0) = 0
        and coalesce(r.bagna_pezzo_g, b.bagna_pezzo_g) is null) as completo,
       pr.id as prodotto_id, pr.nome as prodotto_nome, pr.prezzo_banco
  from public.ricette r
  left join public.ricette b on b.id = r.base_id
  left join dir d on d.ricetta_id = r.id
  left join dir db on db.ricetta_id = r.base_id
  left join comp c on c.ricetta_id = r.id
  left join lateral (select p.id, p.nome, p.prezzo_banco from public.prodotti p where p.ricetta_id = r.id order by p.id limit 1) pr on true;
