-- 0296: su richiesta del titolare (18/11/2026) il fornitore Miraglia S.r.l. (P.IVA 05956621212: olive e capperi) è AMMESSO.
-- Era «Non è merce» (scelta presa dall'anagrafica fornitori) e escluso dal magazzino. Ora: merce per Lotti e dentro il magazzino.
-- L'articolo «olive nere Gaeta bicchiere» era stato escluso per errore come monouso (parola «bicchiere»): rimesso in coda,
-- e la regola lotti_non_prodotto non esclude più come monouso i prodotti con olive o capperi nel nome.
-- Nulla viene cancellato: la scelta si può invertire dalla scheda Fornitore.

update public.lotti_fornitori
   set stato = 'merce', deciso_il = now(), deciso_da = 'titolare 18/11/2026 (olive e capperi ammessi)',
       motivo_esclusione = null, motivo_magazzino = null, magazzino_deciso_il = now(),
       magazzino_deciso_da = 'titolare 18/11/2026 (olive e capperi ammessi)'
 where soggetto_id = (select id from public.soggetti where partita_iva = '05956621212' limit 1)
   and stato <> 'merce';

update public.fornitori_anagrafica
   set escluso_magazzino = false, aggiornato_il = now(), aggiornato_da = 'titolare 18/11/2026'
 where soggetto_id = (select id from public.soggetti where partita_iva = '05956621212' limit 1)
   and escluso_magazzino is true;

insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
select s.id, x.scelta, false, 'ammesso dal titolare: olive e capperi', 'titolare 18/11/2026'
from public.soggetti s cross join (values ('lotti'), ('magazzino')) x(scelta)
where s.partita_iva = '05956621212'
  and not exists (select 1 from public.fornitori_esclusioni_storico h
                  where h.soggetto_id = s.id and h.scelta = x.scelta and h.escluso = false and h.deciso_da = 'titolare 18/11/2026');

update public.articoli_fornitore
   set stato = 'da_associare', nome_nostro_id = null, deciso_il = now(), deciso_da = 'titolare 18/11/2026 (olive ammesse)'
 where soggetto_id = (select id from public.soggetti where partita_iva = '05956621212' limit 1)
   and stato = 'escluso';

do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.lotti_non_prodotto(text)'::regprocedure);
  d := replace(d, $a$)' then 'minuteria e monouso'$a$,
                  $b$)' and d !~ '(\molive\M|\moliva\M|capper)' then 'minuteria e monouso'$b$);
  execute d;
end $mig$;
