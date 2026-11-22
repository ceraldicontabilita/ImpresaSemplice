-- 0612: il metodo di pagamento del fornitore ha una sola fonte: fornitori_anagrafica.metodo (22/11/2026).
-- Prima: i bottoni Cassa/Banca/Misto della pagina «Fatture da collegare» scrivevano in fornitori_metodi_pagamento,
-- che la scheda fornitore (fornitori_scheda) non legge; la vista fatture_pagamento_controllo univa le due tabelle
-- per partita IVA o nome. Ora:
-- 1) la vista legge solo fornitori_anagrafica: prima per soggetto_id, poi per partita IVA, poi per nome;
-- 2) la pagina salva con fornitore_salva (come la scheda fornitore);
-- 3) fornitori_metodi_pagamento resta come storico; se una pagina vecchia (non ricaricata) ci scrive ancora,
--    un trigger porta il metodo in fornitori_anagrafica, così non si perde;
-- 4) Any Lamp B.V. aveva «banca» solo nella tabella vecchia (rapporto Fatture ricevute 2026 del titolare, 23/09/2026):
--    copiato nell'anagrafica. EDILIZIA SANTAMARIA (cassa nell'anagrafica, banca nella tabella vecchia) resta com'è:
--    la scelta è del titolare (promemoria).
-- Nessuna riga cancellata.

create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
with f as (
  select f.id, f.numero, f.data, f.soggetto_id, s.denominazione, s.partita_iva, f.totale,
         coalesce(f.netto_da_pagare, f.totale) as dovuto,
         coalesce((select sum(b.importo) from public.banca_collegamenti b where b.fattura_id = f.id and b.annullato_il is null), 0::numeric) as collegato,
         coalesce((select sum(- p.importo) from public.prima_nota p where p.fattura_id = f.id and p.annullato_il is null and p.esito = 'dichiarato'), 0::numeric) as dichiarato,
         coalesce((select sum(c.importo) from public.fatture_compensate c where c.fattura_id = f.id and c.valido), 0::numeric) as compensato,
         coalesce((select sum(cp.importo) from public.pagamenti_carte_personali cp where cp.fattura_id = f.id and cp.annullato_il is null), 0::numeric) as carte_personali
    from public.fatture f
    join public.soggetti s on s.id = f.soggetto_id
   where f.verso = 'ricevuta' and f.data >= date '2026-01-01' and not coalesce(f.nota_credito, false)
), x as (
  select f.*,
         coalesce(
           (select a.metodo from public.fornitori_anagrafica a where a.soggetto_id = f.soggetto_id and a.metodo is not null limit 1),
           (select a.metodo from public.fornitori_anagrafica a where a.partita_iva = f.partita_iva and a.metodo is not null order by a.chiave limit 1),
           (select a.metodo from public.fornitori_anagrafica a where a.partita_iva is null and a.metodo is not null
               and public.chiave_nome(a.nome) = public.chiave_nome(f.denominazione) order by a.chiave limit 1)
         ) as metodo
    from f
)
select id, numero, data, soggetto_id, denominazione, partita_iva, totale, dovuto, collegato, metodo,
  case
    when collegato >= dovuto - 0.005 then 'pagata_in_banca'
    when collegato + dichiarato >= dovuto - 0.005 and dichiarato > 0 then 'pagata_dichiarata'
    when compensato > 0 and collegato + dichiarato + compensato >= dovuto - 0.005 then 'compensata_nota_credito'
    when carte_personali > 0 and collegato + dichiarato + compensato + carte_personali >= dovuto - 0.005 then 'pagata_carta_personale'
    when collegato + dichiarato + carte_personali >= dovuto - 0.105 and collegato + dichiarato + carte_personali > 0 then 'pagata_differenza_minima'
    when collegato + dichiarato + carte_personali > 0 then 'pagata_in_parte'
    when metodo = 'non si paga' then 'non_da_pagare'
    when metodo = 'cassa' and exists (select 1 from public.fatture_contanti_app ca where ca.fattura_id = x.id) then 'pagata_contanti'
    when metodo = 'cassa' then 'cassa_da_verificare'
    when metodo is null then 'senza_metodo'
    when metodo = 'misto' then 'misto_da_decidere'
    else 'banca_da_collegare'
  end as stato,
  dichiarato, compensato, carte_personali
from x;

-- 3) scritture rimaste sulla tabella vecchia: il metodo va nell'anagrafica
create or replace function public.fornitori_metodi_pagamento_in_anagrafica()
returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if new.metodo is null or new.metodo not in ('cassa', 'banca', 'misto', 'non si paga') then return new; end if;
  update public.fornitori_anagrafica a
     set metodo = new.metodo, aggiornato_il = now(), aggiornato_da = coalesce(auth.jwt()->>'email', 'tabella vecchia fornitori_metodi_pagamento')
   where a.metodo is distinct from new.metodo
     and ((new.partita_iva is not null and a.partita_iva = new.partita_iva)
          or (new.partita_iva is null and public.chiave_nome(a.nome) = public.chiave_nome(new.nome)));
  return new;
end $$;

create or replace trigger fornitori_metodi_pagamento_in_anagrafica
  after insert or update of metodo on public.fornitori_metodi_pagamento
  for each row execute function public.fornitori_metodi_pagamento_in_anagrafica();

comment on table public.fornitori_metodi_pagamento is 'Storico (fino al 22/11/2026). Il metodo di pagamento del fornitore si legge e si scrive solo in fornitori_anagrafica.metodo (0612).';
comment on table public.anagrafica_fornitori is 'Storico del vecchio gestionale: non letta da nessuna pagina. Il metodo di pagamento sta in fornitori_anagrafica.metodo (0612).';

-- 4) Any Lamp B.V.: metodo scritto solo nella tabella vecchia
update public.fornitori_anagrafica
   set metodo = 'banca', aggiornato_il = now(), aggiornato_da = 'rapporto Fatture ricevute 2026 del titolare (23/09/2026), da fornitori_metodi_pagamento (0612)'
 where partita_iva = '821186462B01' and metodo is null;

-- fonte del dato
update public.fonti_dati
   set associazione = replace(associazione, 'dall''anagrafica del fornitore (fornitori_anagrafica, fornitori_metodi_pagamento)', 'dall''anagrafica del fornitore (solo fornitori_anagrafica.metodo, per soggetto_id; la scheda fornitore e la pagina «Da collegare» scrivono lì)'),
       aggiornato_il = now()
 where chiave = 'fatture_ricevute';

-- promemoria: EDILIZIA SANTAMARIA ha due metodi diversi
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-22', 'Metodo di pagamento: EDILIZIA SANTAMARIA IMPORT EXPORT SRL',
 'Nell''anagrafica fornitori è «cassa» (esportazione del vecchio gestionale, 12/11/2026); nel tuo rapporto Fatture ricevute 2026 (23/09/2026) era «banca». Oggi vale «cassa» (1 fattura nel 2026). Quale è giusto? Si cambia nella scheda del fornitore.'
where not exists (select 1 from public.promemoria_titolare where argomento = 'Metodo di pagamento: EDILIZIA SANTAMARIA IMPORT EXPORT SRL');

-- albero delle relazioni (0611): le due tabelle vecchie sono storico, la fonte è fornitori_anagrafica
update public.albero_relazioni
   set protezione = 'copia di prova o storico',
       nota = 'storico del metodo di pagamento (0612): la fonte è fornitori_anagrafica.metodo; le scritture rimaste passano lì con un trigger'
 where da_tabella = 'fornitori_metodi_pagamento' and da_colonna = 'partita_iva';
update public.albero_tabelle
   set nota = 'storico (0612): il metodo di pagamento si legge e si scrive solo in fornitori_anagrafica.metodo'
 where tabella in ('fornitori_metodi_pagamento', 'anagrafica_fornitori');
