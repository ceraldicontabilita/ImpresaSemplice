-- 0358: ricontrollo dei PDF arrivati dalla posta rimasti senza categoria (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione.

-- 1) UNICO 2003 (secondo file, 954 KB, diverso dalla copia già archiviata da 396 KB): Dichiarazioni fiscali, anno 2003.
update public.documenti set categoria = 'Dichiarazioni fiscali', anno_riferimento = 2003
 where id = '48dbb363-1351-4d71-a3e5-851926893fbf' and categoria is null;
update public.documenti set anno_riferimento = 2003
 where id = '109d38d9-751a-43d8-8e98-47b6fe84d81b' and anno_riferimento is null;

-- 2) Due F24 IMU intestati a CERALDI MICHELE (codice fiscale persona, non la società): file personali.
update public.documenti set categoria = 'File personali - Michele Ceraldi'
 where id in ('870c7825-72fb-42fd-a1b4-cd640872076a', 'a1198607-7e6a-4b6a-a851-af2078d996b6') and categoria = 'F24';
update public.drive_pdf set spostato_il = null, spostato_in = null, tentativi_spostamento = 0, errore_spostamento = null
 where drive_id in ('1vjFJqZHV38oSMN3pRr7FeFKdiu2Y0Ovx', '1V1fZrf2AX0KIYEY_WmLtxFlkcXwWvdof') and spostato_in = '04 Tributi e contributi/Varie';

-- 3) Registro delle correzioni
insert into public.categorie_correzioni (documento_id, da, a, motivo)
select v.documento_id, v.da, v.a, v.motivo from (values
  ('48dbb363-1351-4d71-a3e5-851926893fbf'::uuid, 'senza categoria', 'Dichiarazioni fiscali', 'UNICO 2003, Redditi società di capitali, CERALDI GROUP SRL: file diverso dalla copia già archiviata'),
  ('870c7825-72fb-42fd-a1b4-cd640872076a'::uuid, 'F24', 'File personali - Michele Ceraldi', 'F24 IMU con codice fiscale della persona (CERALDI MICHELE), non della società'),
  ('a1198607-7e6a-4b6a-a851-af2078d996b6'::uuid, 'F24', 'File personali - Michele Ceraldi', 'F24 IMU con codice fiscale della persona (CERALDI MICHELE), non della società')
) as v(documento_id, da, a, motivo)
where not exists (select 1 from public.categorie_correzioni c where c.documento_id = v.documento_id and c.a = v.a);

-- 4) Domanda per il titolare: INAIL fac-simile e due PDF che sono solo immagini
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select '2026-11-21', 'Tre PDF da guardare a mano (ricontrollo del 19/11/2026)', $d$1) «fac_simile_f24.pdf» del 12/02/2026 (studio Ferrantini): è un fac-simile INAIL di 159,18 euro, codice ditta 18506582, intestato a CERALDI ANTONIETTA (codice fiscale CRLNNT75M55F352C). È della società o è personale di Antonietta? Se è della società va in «Tributi e contributi», se è personale va in «File personali».
2) «F24 sig ceraldi M.pdf» del 19/06/2026 (Marotta): è solo un'immagine, il sistema non riesce a leggere il testo. Va guardato a mano.
3) «DOC261112.pdf» del 26/11/2012 (Ferrantini): è solo un'immagine, il sistema non riesce a leggere il testo. Va guardato a mano.
I tre file sono già in Drive, nella cartella «00 DA LEGGERE».$d$
where not exists (select 1 from public.promemoria_titolare where argomento like 'Tre PDF da guardare a mano%');
