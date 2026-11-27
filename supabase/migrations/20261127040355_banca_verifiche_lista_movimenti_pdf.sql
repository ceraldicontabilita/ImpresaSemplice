alter table public.banca_verifiche_documentali add column lista_banca_url text check (lista_banca_url like 'https://drive.google.com/%');
create or replace view public.banca_verifiche_elenco with (security_invoker=true) as
 SELECT b.id AS collegamento_id,
    b.movimento_id,
    b.fattura_id,
    b.importo AS quota,
    m.data_contabile,
    m.importo AS importo_banca,
    m.descrizione,
    m.riga,
    f.numero,
    f.denominazione,
    f.drive_id AS fattura_drive_id,
    v.esito,
    v.motivazione,
    v.messaggio_url,
    c.confermato_il,
    e.provvisorio,
    d.nome_file AS estratto,
    ( SELECT min(dp.drive_id) AS min
           FROM documenti_posizioni dp
          WHERE dp.documento_id = e.documento_id) AS estratto_drive_id,
    v.dichiarazione_sovrapposta_id,
    v.lista_banca_url
   FROM banca_verifiche_documentali v
     JOIN banca_collegamenti b ON b.id = v.collegamento_id AND b.annullato_il IS NULL
     JOIN movimenti_banca m ON m.id = b.movimento_id
     JOIN estratti e ON e.id = m.estratto_id
     LEFT JOIN documenti d ON d.id = e.documento_id
     JOIN fatture_elenco f ON f.id = b.fattura_id
     LEFT JOIN banca_collegamenti_conferme c ON c.collegamento_id = b.id;
