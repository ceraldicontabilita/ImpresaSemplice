-- 0542: «associazione pagamenti» in un solo posto (titolare 20/11/2026: «ogni volta che arriva un documento il gestionale deve chiedersi sempre queste domande: vuoi creare una skill per associare i pagamenti?»).
-- 1) documenti_candidati(importo, data, giorni): dato un pagamento, cerca in TUTTE le fonti che possono spiegarlo, non solo le fatture:
--    fatture, fatture estere, verbali e ricevute PagoPA, tributi locali, F24, assegni, stipendi (partitario), finanziamenti e movimenti soci, carte personali, noleggi, mutui.
--    Ogni riga dice la fonte, il riferimento, la data, l'importo e una nota (es. «già collegata alla banca»).
-- 2) movimenti_banca_senza_spiegazione: uscite BPM dal 01/01/2026 che nessuna fonte spiega (nessun collegamento a fattura, prima nota, stipendio, socio, verbale, assegno, F24, mutuo, noleggio, assicurazione, PayPal),
--    con i documenti candidati trovati da documenti_candidati. Serve per il controllo di ogni mattina e per la skill «associa-pagamento».
create or replace function public.documenti_candidati(p_importo numeric, p_data date, p_giorni integer default 45)
returns table (fonte text, riferimento text, data date, importo numeric, nota text)
language sql stable security invoker set search_path = '' as $f$
  select 'fattura'::text, (s.denominazione || ' n. ' || f.numero)::text, f.data, f.totale,
         (case when exists (select 1 from public.banca_collegamenti b where b.fattura_id = f.id and b.annullato_il is null) then 'già collegata alla banca' else 'non ancora collegata' end)::text
  from public.fatture f join public.soggetti s on s.id = f.soggetto_id
  where abs(abs(f.totale) - abs(p_importo)) < 0.005 and f.data between p_data - p_giorni and p_data + p_giorni
  union all
  select 'fattura estera', (fe.fornitore || ' n. ' || fe.numero), fe.data, fe.totale, (fe.valuta || ': ' || coalesce(fe.pagamento, ''))
  from public.fatture_estere fe
  where abs(fe.totale - abs(p_importo)) < 0.005 and fe.data between p_data - p_giorni and p_data + p_giorni
  union all
  select 'verbale / PagoPA', coalesce(g.verbale, left(g.oggetto, 40), 'ricevuta senza numero'), g.data_pagamento, g.totale,
         (coalesce(g.targa, '') || ' ' || coalesce(g.ente, '') || ' via ' || coalesce(g.psp, '') || ' (importo ' || g.importo || ' + commissione ' || coalesce(g.commissione, 0) || ')')
  from public.pagopa_documenti g
  where g.attivo and g.data_pagamento between p_data - 3 and p_data + 3 and abs(g.totale - abs(p_importo)) < 0.005
  union all
  select 'verbale (importo dovuto)', e.numero, e.data_violazione, abs(p_importo), (e.targa || ': 5 giorni ' || coalesce(e.importo_5gg::text, '-') || ', 60 giorni ' || coalesce(e.importo_60gg::text, '-') || ', ruolo ' || coalesce(e.importo_ruolo::text, '-') || ' - ' || coalesce(e.esito, ''))
  from public.verbali_elenco e
  where (abs(coalesce(e.importo_5gg, -1) - abs(p_importo)) < 0.005 or abs(coalesce(e.importo_60gg, -1) - abs(p_importo)) < 0.005 or abs(coalesce(e.importo_ruolo, -1) - abs(p_importo)) < 0.005)
    and e.data_violazione between p_data - 120 and p_data
  union all
  select 'tributo locale', coalesce(t.numero_atto, t.codice_avviso, t.oggetto, 'senza numero'), coalesce(t.data_pagamento, t.scadenza, t.data_atto), coalesce(t.importo_totale, t.importo),
         (coalesce(t.ente_creditore, '') || ' ' || coalesce(t.tributo, '') || ' ' || coalesce(t.esito, ''))
  from public.letture_tributi_locali t
  where (abs(coalesce(t.importo_totale, -1) - abs(p_importo)) < 0.005 or abs(coalesce(t.importo, -1) - abs(p_importo)) < 0.005)
    and coalesce(t.data_pagamento, t.scadenza, t.data_atto) between p_data - p_giorni and p_data + p_giorni
  union all
  select 'F24 (delega)', coalesce(d.periodo, d.id::text), d.scadenza, d.totale_debito, (coalesce(d.stato, '') || ' ' || coalesce(d.fonte, ''))
  from public.f24_deleghe d
  where abs(d.totale_debito - abs(p_importo)) < 0.005 and d.scadenza between p_data - p_giorni and p_data + p_giorni
  union all
  select 'assegno', ('n. ' || a.numero), coalesce(a.data_addebito, a.data_emissione, a.data_consegna), a.importo, (coalesce(a.beneficiario, '') || ' ' || coalesce(a.stato, ''))
  from public.assegni a
  where abs(a.importo - abs(p_importo)) < 0.005 and coalesce(a.data_addebito, a.data_emissione, a.data_consegna) between p_data - p_giorni and p_data + p_giorni
  union all
  select 'stipendio (partitario)', (x.dipendente || ' ' || x.tipo), x.data, x.importo, coalesce(x.riferimento, '')
  from public.partitario_stipendi x
  where not coalesce(x.escluso, false) and abs(x.importo - abs(p_importo)) < 0.005 and x.data between p_data - 10 and p_data + 10
  union all
  select 'finanziamento / rimborso socio', (f.socio || ' ' || f.direzione), f.data, f.importo, coalesce(f.riferimento, '')
  from public.finanziamenti_soci f
  where abs(f.importo - abs(p_importo)) < 0.005 and f.data between p_data - 10 and p_data + 10
  union all
  select 'movimento socio', (m.socio || ' ' || m.categoria), m.data, m.importo, coalesce(m.causale, '')
  from public.movimenti_soci m
  where abs(m.importo - abs(p_importo)) < 0.005 and m.data between p_data - 10 and p_data + 10
  union all
  select 'carta personale', (c.intestatario || ' ' || coalesce(c.descrizione, '')), c.data, c.importo, ''
  from public.pagamenti_carte_personali c
  where abs(c.importo - abs(p_importo)) < 0.005 and c.data between p_data - p_giorni and p_data + p_giorni
  union all
  select 'noleggio', (n.targa || ' ' || coalesce(n.tipo, '')), n.data_pagamento, n.importo, coalesce(n.descrizione, '')
  from public.noleggi_pagamenti n
  where abs(n.importo - abs(p_importo)) < 0.005 and n.data_pagamento between p_data - p_giorni and p_data + p_giorni
  union all
  select 'mutuo / finanziamento (rata)', ('n. ' || mp.numero), mp.data_contabile, mp.totale, ''
  from public.mutui_pagamenti mp
  where abs(mp.totale - abs(p_importo)) < 0.005 and mp.data_contabile between p_data - 10 and p_data + 10
  order by 1, 3;
$f$;
grant execute on function public.documenti_candidati(numeric, date, integer) to authenticated;

create or replace view public.movimenti_banca_senza_spiegazione with (security_invoker = true) as
select m.id, m.data_contabile as data, m.importo, m.descrizione,
       (select string_agg(c.fonte || ': ' || c.riferimento || ' ' || c.data || ' (' || c.nota || ')', ' ; ') from public.documenti_candidati(m.importo, m.data_contabile, 45) c) as candidati
from public.movimenti_banca m join public.conti co on co.id = m.conto_id
where m.importo < 0 and m.data_contabile >= date '2026-01-01' and co.banca = 'Banco BPM'
  and not exists (select 1 from public.banca_collegamenti x where x.movimento_id = m.id and x.annullato_il is null)
  and not exists (select 1 from public.prima_nota x where x.movimento_id = m.id and x.annullato_il is null)
  and not exists (select 1 from public.partitario_stipendi x where x.movimento_id = m.id)
  and not exists (select 1 from public.finanziamenti_soci x where x.movimento_id = m.id)
  and not exists (select 1 from public.movimenti_soci x where x.movimento_id = m.id)
  and not exists (select 1 from public.verbali_pagamenti x where x.movimento_id = m.id)
  and not exists (select 1 from public.assegni x where x.movimento_id = m.id)
  and not exists (select 1 from public.assicurazioni_pagamenti x where x.movimento_id = m.id)
  and not exists (select 1 from public.f24_deleghe_pagamenti x where x.movimento_id = m.id)
  and not exists (select 1 from public.mutui_pagamenti x where x.movimento_id = m.id)
  and not exists (select 1 from public.noleggi_pagamenti x where x.movimento_id = m.id)
  and not exists (select 1 from public.fatture_estere x where x.movimento_id = m.id)
  and not exists (select 1 from public.paypal_movimenti x where x.movimento_banca_id = m.id);
alter view public.movimenti_banca_senza_spiegazione set (security_invoker = true);
