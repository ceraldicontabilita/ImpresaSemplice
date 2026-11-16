-- Secondo giro di revisione (16/11/2026): stessa tabella, colonna ronda. 25 documenti per categoria nelle categorie con più errori,
-- esclusi quelli già rivisti. Eliminati dal Drive i 6 file con credenziali in chiaro (testo redatto).
alter table public.revisione_classificazioni add column if not exists ronda int not null default 1;
insert into public.revisione_classificazioni (documento_id, categoria_attuale, gruppo, ronda)
select id, categoria, abs(hashtext(id::text)) % 6, 2 from (
  select d.id, d.categoria, row_number() over (partition by d.categoria order by md5(d.id::text)) rn
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.categoria in ('Da verificare','Fatture estere','Acquisti online - ricevute','Fornitori - estratti conto','Fornitori - solleciti e interessi',
    'PEC e comunicazioni','Camera di Commercio','Auto e noleggio','Personale - contratti','Riscossione e cartelle','Banca - comunicazioni',
    'Utenze','Personale - presenze','Personale - prospetti paghe','Contabilità - registri','Contabilità - schede contabili',
    'Verbali e sanzioni','PagoPA','Bollettini e avvisi di pagamento','Edilizia e lavori','Assicurazioni','Atti societari')
    and length(t.testo) > 80 and not exists (select 1 from public.revisione_classificazioni r where r.documento_id = d.id)) x
where rn <= 25
on conflict (documento_id) do nothing;
