-- 0287: collegamento dei nomi nostri Acquaviva/Vandemoortele (0277) ai prodotti del banco che li rivendono (17/11/2026, richiesta del titolare: «collega i nomi nostri di Acquaviva alle ricette»).
-- Verifica: nessuna ricetta del ricettario usa questi prodotti come ingrediente (cornetti e sfogliatelle del ricettario sono fatti da zero).
-- I prodotti «che non produciamo» (origine = 'diretto') non possono avere una ricetta (vincolo prodotti_check: ricetta ⇔ origine 'ricetta', e «da ricetta» significa
-- «lo produciamo» con ingredienti e allergeni dalla ricetta): quindi non si cambia il prodotto. Si crea un collegamento a parte, prodotto del banco → nome nostro + grammi del pezzo,
-- e una vista che calcola costo a pezzo (ultimo prezzo di fattura €/kg × grammi) e margine sul prezzo al banco.
-- Collegati solo gli abbinamenti sicuri per nome. Non collegati: Croissant Vuoto, Croissant Crema, Lampone, Ischitano e gli altri senza prodotto Acquaviva chiaro.
create table if not exists public.prodotti_nome_nostro (
  prodotto_id integer primary key references public.prodotti(id),
  nome_nostro_id uuid not null references public.nomi_nostri(id),
  grammi_pezzo numeric not null check (grammi_pezzo > 0),
  nota text,
  creato_il timestamptz not null default now()
);
alter table public.prodotti_nome_nostro enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.prodotti_nome_nostro'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.prodotti_nome_nostro for select using ((select public.ammesso()));
  end if;
end $p$;

insert into public.prodotti_nome_nostro (prodotto_id, nome_nostro_id, grammi_pezzo, nota)
select v.prodotto_id, n.id, v.grammi, 'abbinamento per nome, 17/11/2026: da confermare'
  from (values
    (291, 'Cornetto Calise dritto crema e amarena 105 g', 105),
    (443, 'Cornetto dritto integrale vuoto 65 g', 65),
    (465, 'Cornetto dritto multicereali al miele 80 g', 80),
    (456, 'Cornetto curvo multicereali frutti di bosco 80 g', 80),
    (473, 'Cornetto vegano melagrana e avena 85 g', 85),
    (482, 'Cornetto vegano curvo vuoto 70 g', 70),
    (403, 'Croissant dritto crema cannella e mela burro 95 g', 95)
  ) v(prodotto_id, nome, grammi)
  join public.nomi_nostri n on lower(btrim(n.nome)) = lower(v.nome)
  join public.prodotti p on p.id = v.prodotto_id
on conflict (prodotto_id) do nothing;

create or replace view public.prodotti_acquistati_margini with (security_invoker = true) as
select p.id as prodotto_id, p.nome as prodotto, n.nome as nome_nostro, l.grammi_pezzo,
       u.prezzo_confronto as prezzo_kg, u.data_fattura as prezzo_del,
       round(l.grammi_pezzo / 1000.0 * u.prezzo_confronto, 3) as costo_pezzo,
       p.prezzo_banco,
       case when p.prezzo_banco > 0 then round(p.prezzo_banco - l.grammi_pezzo / 1000.0 * u.prezzo_confronto, 2) end as margine_eur,
       case when p.prezzo_banco > 0 then round((p.prezzo_banco - l.grammi_pezzo / 1000.0 * u.prezzo_confronto) / p.prezzo_banco * 100, 1) end as margine_pct
  from public.prodotti_nome_nostro l
  join public.prodotti p on p.id = l.prodotto_id
  join public.nomi_nostri n on n.id = l.nome_nostro_id
  left join public.ordini_prezzi_ultimi u on u.nome_nostro_id = l.nome_nostro_id and u.unita_confronto = '€/kg';
comment on view public.prodotti_acquistati_margini is 'Prodotti del banco acquistati e rivenduti: costo a pezzo (€/kg di fattura × grammi) e margine sul prezzo al banco. Il margine non è l''utile netto.';
