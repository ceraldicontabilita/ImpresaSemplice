-- 0641 (23/11/2026): richiesta del titolare.
-- 1) Le fatture estere stanno in «Fatture ricevute / Fatture estere / <anno>»:
--    01 Fatture/Estere/<anno> diventa 01 Fatture/Ricevute/Fatture estere/<anno>.
--    La cartella del PC, sincronizzata con Drive, è già stata spostata: gli id delle cartelle su Drive restano uguali.
-- 2) Regola scritta: la cartella si decide solo da dati letti nel contenuto:
--    tipo, intestatario (P.IVA o CF), paese del venditore e anno. Se uno manca, il file è «incerto» e non si sposta.
--    Fattura estera = venditore (cedente) con P.IVA o indirizzo non italiano, letto nel PDF
--    (marketplace: riga «Venduto da … P. IVA»).
--    Amazon EU S.à r.l. Succursale Italiana (IT08973230967) è italiana; le filiali ES/DE/PL sono estere.

update public.cartelle_drive
   set percorso = '01 Fatture/Ricevute/Fatture estere' || substr(percorso, length('01 Fatture/Estere') + 1)
 where percorso = '01 Fatture/Estere' or percorso like '01 Fatture/Estere/%';

update public.censimento_contenuto
   set cartella = '01 Fatture/Ricevute/Fatture estere' || substr(cartella, length('01 Fatture/Estere') + 1)
 where cartella like '01 Fatture/Estere/%';

update public.drive_pdf
   set spostato_in = '01 Fatture/Ricevute/Fatture estere' || substr(spostato_in, length('01 Fatture/Estere') + 1)
 where spostato_in like '01 Fatture/Estere/%';

do $$
declare d text;
begin
  select pg_get_functiondef('public.cartella_di_categoria'::regproc) into d;
  execute replace(d, '''01 Fatture/Estere/''', '''01 Fatture/Ricevute/Fatture estere/''');
  select pg_get_functiondef('public.leggi_fatture_estere'::regproc) into d;
  execute replace(d, '''01 Fatture/Estere%''', '''01 Fatture/Ricevute/Fatture estere%''');
end $$;

update public.fonti_dati
   set cartella_drive = '01 Fatture/Ricevute/Fatture estere/<anno>',
       si_legge_da = 'Contenuto del PDF: è estera se il venditore (cedente) ha P.IVA o indirizzo non italiano. Nei marketplace conta la riga «Venduto da … P. IVA», non la piattaforma: Amazon EU Succursale Italiana (IT08973230967) è italiana, le filiali di Spagna, Germania e Polonia sono estere. Anno = data della fattura letta nel PDF. Se il venditore o l''anno non si leggono, il file resta «incerto». Mai il nome del file.',
       aggiornato_il = now()
 where chiave = 'fatture_estere';

insert into public.fonti_dati (chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione, aggiornato_il)
values ('regola_cartella_intestatario', 'Documenti e Drive', 'Regola: cartella decisa da tipo + intestatario + paese + anno',
  'Ogni documento (posta, Drive, cartella del PC)',
  '07 Società/… e le altre cartelle della società solo se il PDF nomina la società (P.IVA 04523831214 o CERALDI GROUP); CF di una persona → 95 File personali/<persona>',
  'Contenuto: tipo, intestatario (P.IVA o CF), paese del venditore e anno letti nel PDF. Se uno manca il file è «incerto» e resta dov''è. Prima di spostare: resoconto, controllo a campione (30 file per categoria) e sì del titolare (23/11/2026: utenze sbagliate al 37% perché l''intestatario non era controllato).',
  array['censimento-contenuto'], 'censimento_contenuto, documenti, cartelle_drive', 'censimento_confronto',
  'Da dove arrivano i dati', 'intestatario per P.IVA/CF letto nel testo; persona → 95 File personali', now())
on conflict (chiave) do update set cartella_drive = excluded.cartella_drive, si_legge_da = excluded.si_legge_da, aggiornato_il = now();
