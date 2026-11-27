insert into public.albero_tabelle(tabella,ramo,ruolo,nota) values ('banca_verifiche_documentali','Banca e pagamenti','legame','Riscontri documentali per quota di fattura e movimento bancario');
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione) values
('banca_verifiche_documentali','collegamento_id','banca_collegamenti','id','chiave esterna'),
('banca_verifiche_documentali','dichiarazione_sovrapposta_id','prima_nota','id','chiave esterna');
create table public.banca_verifiche_documentali (
  collegamento_id bigint primary key references public.banca_collegamenti(id),
  esito text not null check (esito in ('documentato','confermato_titolare','ripartizione_da_verificare')),
  motivazione text not null,
  messaggio_url text check (messaggio_url like 'https://mail.google.com/%'),
  dichiarazione_sovrapposta_id bigint unique references public.prima_nota(id),
  verificato_il timestamptz not null default now()
);
alter table public.banca_verifiche_documentali enable row level security;
create policy lettura_ammessi on public.banca_verifiche_documentali for select to authenticated using ((select public.ammesso()));
revoke all on public.banca_verifiche_documentali from public, anon, authenticated;
grant select on public.banca_verifiche_documentali to authenticated;

create view public.banca_verifiche_elenco with (security_invoker=true) as
select b.id collegamento_id,b.movimento_id,b.fattura_id,b.importo quota,m.data_contabile,m.importo importo_banca,m.descrizione,m.riga,
       f.numero,f.denominazione,f.drive_id fattura_drive_id,v.esito,v.motivazione,v.messaggio_url,
       c.confermato_il,e.provvisorio,d.nome_file estratto,
       (select min(dp.drive_id) from public.documenti_posizioni dp where dp.documento_id=e.documento_id) estratto_drive_id,
       v.dichiarazione_sovrapposta_id
from public.banca_verifiche_documentali v join public.banca_collegamenti b on b.id=v.collegamento_id and b.annullato_il is null
join public.movimenti_banca m on m.id=b.movimento_id join public.estratti e on e.id=m.estratto_id
left join public.documenti d on d.id=e.documento_id join public.fatture_elenco f on f.id=b.fattura_id
left join public.banca_collegamenti_conferme c on c.collegamento_id=b.id;
revoke all on public.banca_verifiche_elenco from public, anon, authenticated;
grant select on public.banca_verifiche_elenco to authenticated;

-- Escludi solo dichiarazioni per cui è stata verificata e registrata la sovrapposizione con una quota attiva.
create or replace view public.fatture_pagamento_controllo with (security_invoker=true) as
 WITH f AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            s.denominazione,
            s.partita_iva,
            s.codice_fiscale,
            f.totale,
            COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
            COALESCE(( SELECT sum(b.importo) AS sum
                   FROM banca_collegamenti b
                  WHERE b.fattura_id = f.id AND b.annullato_il IS NULL), 0::numeric) AS collegato,
            COALESCE(( SELECT sum(- p.importo) AS sum
                   FROM prima_nota p
                  WHERE p.fattura_id = f.id AND p.annullato_il IS NULL AND p.esito = 'dichiarato'::text
                    AND NOT EXISTS (
                      SELECT 1 FROM public.banca_verifiche_documentali v
                      JOIN public.banca_collegamenti b ON b.id = v.collegamento_id
                      WHERE v.dichiarazione_sovrapposta_id = p.id AND b.annullato_il IS NULL
                        AND b.fattura_id = p.fattura_id AND b.importo = -p.importo
                    )), 0::numeric) AS dichiarato,
            COALESCE(( SELECT sum(c.importo) AS sum
                   FROM fatture_compensate c
                  WHERE c.fattura_id = f.id AND c.valido), 0::numeric) AS compensato,
            COALESCE(( SELECT sum(cp.importo) AS sum
                   FROM pagamenti_carte_personali cp
                  WHERE cp.fattura_id = f.id AND cp.annullato_il IS NULL), 0::numeric) AS carte_personali
           FROM fatture f
             JOIN soggetti s ON s.id = f.soggetto_id
          WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-01-01'::date AND NOT COALESCE(f.nota_credito, false)
        ), x AS (
         SELECT f.id,
            f.numero,
            f.data,
            f.soggetto_id,
            f.denominazione,
            f.partita_iva,
            f.totale,
            f.dovuto,
            f.collegato,
            f.dichiarato,
            f.compensato,
            f.carte_personali,
                CASE
                    WHEN esatta.chiave IS NOT NULL THEN esatta.metodo
                    ELSE canonica.metodo
                END AS metodo,
                CASE
                    WHEN esatta.chiave IS NOT NULL THEN esatta.metodo_valido_dal
                    ELSE canonica.metodo_valido_dal
                END AS metodo_valido_dal
           FROM f
             LEFT JOIN fornitori_anagrafica esatta ON esatta.soggetto_id = f.soggetto_id
             LEFT JOIN LATERAL ( SELECT min(a.metodo) AS metodo,
                    min(a.metodo_valido_dal) AS metodo_valido_dal
                   FROM fornitori_anagrafica a
                  WHERE esatta.chiave IS NULL AND NULLIF(f.partita_iva, ''::text) = a.partita_iva
                 HAVING count(*) = 1 AND bool_and(COALESCE(NULLIF(f.codice_fiscale, ''::text) = NULLIF(a.codice_fiscale, ''::text), false))) canonica ON true
        )
 SELECT id,
    numero,
    data,
    soggetto_id,
    denominazione,
    partita_iva,
    totale,
    dovuto,
    collegato,
    metodo,
        CASE
            WHEN collegato >= (dovuto - 0.005) THEN 'pagata_in_banca'::text
            WHEN (collegato + dichiarato) >= (dovuto - 0.005) AND dichiarato > 0::numeric THEN 'pagata_dichiarata'::text
            WHEN compensato > 0::numeric AND (collegato + dichiarato + compensato) >= (dovuto - 0.005) THEN 'compensata_nota_credito'::text
            WHEN carte_personali > 0::numeric AND (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.005) THEN 'pagata_carta_personale'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) >= (dovuto - 0.105) AND (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_differenza_minima'::text
            WHEN (collegato + dichiarato + compensato + carte_personali) > 0::numeric THEN 'pagata_in_parte'::text
            WHEN (EXISTS ( SELECT 1
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = x.id AND ca.origine_app = 'dichiarato dal titolare'::text)) THEN 'pagata_contanti'::text
            WHEN metodo = 'non si paga'::text THEN 'non_da_pagare'::text
            WHEN (EXISTS ( SELECT 1
               FROM fatture_contanti_app ca
              WHERE ca.fattura_id = x.id)) THEN 'storico_pagata_da_verificare'::text
            WHEN metodo = 'cassa'::text THEN 'cassa_da_verificare'::text
            WHEN metodo IS NULL THEN 'senza_metodo'::text
            WHEN metodo = 'misto'::text THEN 'misto_da_decidere'::text
            ELSE 'banca_da_collegare'::text
        END AS stato,
    dichiarato,
    compensato,
    carte_personali,
    metodo_valido_dal,
    ( SELECT ca.origine_app
           FROM fatture_contanti_app ca
          WHERE ca.fattura_id = x.id) AS origine_pagamento_storico
   FROM x;
