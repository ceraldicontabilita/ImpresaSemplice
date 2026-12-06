-- Collegamento tra cartelle esattoriali e movimenti di banca (titolare, 06/12/2026)
-- Prima non esisteva un posto per dire «questa cartella e' stata pagata da questo addebito»:
-- banca_collegamenti richiede una fattura e cartelle_stato leggeva solo i documenti (ricevute e portale).
-- 0) albero delle relazioni: tabella e chiave esterna scritte prima (docs/ALBERO_RELAZIONI.md)
-- 1) tabella cartelle_pagamenti_banca (sola lettura per gli utenti, come banca_collegamenti)
-- 2) cinque collegamenti sicuri: addebito CBILL AdER dello stesso importo, 3-4 giorni dopo la notifica,
--    nessun altro candidato, nessun collegamento gia' presente
-- 3) cartelle_stato: data_pagamento e importo_pagato si completano con l'addebito collegato.
--    ha_ricevuta resta falso: un addebito non e' la ricevuta della cartella.

insert into public.albero_tabelle (tabella, ramo, ruolo, nota) values
  ('cartelle_pagamenti_banca', 'Fisco e tributi', 'legame', 'addebito di banca che ha pagato una cartella esattoriale');
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('cartelle_pagamenti_banca', 'movimento_id', 'movimenti_banca', 'id', 'chiave esterna');

create table public.cartelle_pagamenti_banca (
  id bigint generated always as identity primary key,
  numero_cartella text not null check (numero_cartella ~ '^[0-9]{20}$'),
  movimento_id bigint not null references public.movimenti_banca (id) on delete restrict,
  data_pagamento date not null,
  importo numeric(14,2) not null check (importo > 0),
  esito text not null check (esito in ('automatico', 'titolare')),
  motivo text not null check (btrim(motivo) <> ''),
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);

create unique index cartelle_pagamenti_banca_movimento_attivo
  on public.cartelle_pagamenti_banca (movimento_id) where annullato_il is null;
create index cartelle_pagamenti_banca_cartella
  on public.cartelle_pagamenti_banca (numero_cartella) where annullato_il is null;

comment on table public.cartelle_pagamenti_banca is
  'Addebiti di banca che hanno pagato una cartella esattoriale. Si annulla con annullato_il e annullato_motivo, non si cancella.';

alter table public.cartelle_pagamenti_banca enable row level security;
create policy lettura_ammessi on public.cartelle_pagamenti_banca
  for select to authenticated using ((select public.ammesso()));
revoke all on public.cartelle_pagamenti_banca from public, anon, authenticated;
grant select on public.cartelle_pagamenti_banca to authenticated;

insert into public.cartelle_pagamenti_banca (numero_cartella, movimento_id, data_pagamento, importo, esito, motivo)
select v.numero, v.movimento_id, m.data_contabile, abs(m.importo), 'titolare',
       'Addebito BOLL.CBILL Agenzia delle Entrate-Riscossione del ' || to_char(m.data_contabile, 'DD/MM/YYYY')
       || ', importo uguale alla cartella (' || abs(m.importo) || ' euro), nessun altro candidato. Confermato dal titolare il 06/12/2026.'
from (values
  ('07120230106039028000', 12962),
  ('07120230120697242000', 12964),
  ('07120240092069805000', 11174),
  ('07120240101365555000', 9461),
  ('07120260037705102000', 8551)
) v(numero, movimento_id)
join public.movimenti_banca m on m.id = v.movimento_id and m.importo < 0;

do $do$
declare
  v_def text;
  v_n int;
begin
  v_def := pg_get_viewdef('public.cartelle_stato'::regclass, true);
  if v_def like '%cartelle_pagamenti_banca%' then return; end if;
  v_n := (length(v_def) - length(replace(v_def, E'    b.data_pagamento,\n    b.importo_pagato,', ''))) / length(E'    b.data_pagamento,\n    b.importo_pagato,');
  if v_n <> 1 then raise exception 'cartelle_stato: testo atteso non trovato (data_pagamento)'; end if;
  v_n := (length(v_def) - length(replace(v_def, 'LEFT JOIN portale p ON p.numero_atto = b.numero_cartella', ''))) / length('LEFT JOIN portale p ON p.numero_atto = b.numero_cartella');
  if v_n <> 1 then raise exception 'cartelle_stato: testo atteso non trovato (join)'; end if;
  v_def := replace(v_def, E'    b.data_pagamento,\n    b.importo_pagato,',
    E'    COALESCE(b.data_pagamento, cb.data_pagamento) AS data_pagamento,\n    COALESCE(b.importo_pagato, cb.importo) AS importo_pagato,');
  v_def := replace(v_def, 'LEFT JOIN portale p ON p.numero_atto = b.numero_cartella',
    'LEFT JOIN portale p ON p.numero_atto = b.numero_cartella
     LEFT JOIN LATERAL (SELECT max(c.data_pagamento) AS data_pagamento, sum(c.importo) AS importo
       FROM public.cartelle_pagamenti_banca c
       WHERE c.numero_cartella = b.numero_cartella AND c.annullato_il IS NULL) cb ON true');
  execute 'create or replace view public.cartelle_stato with (security_invoker = true) as ' || v_def;
end
$do$;
