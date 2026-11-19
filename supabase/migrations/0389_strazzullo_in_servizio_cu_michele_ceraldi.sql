-- 0389: Strazzullo Liliana in servizio e CU di Michele Ceraldi tra i file personali (19/11/2026, ok del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
-- Strazzullo: assunzione dal 19/11/2026 (comunicazione obbligatoria letta nel PDF). Titolare: «inseriscila in servizio, entra in HR».
insert into public.dipendenti (nominativo, codice_fiscale, attivo, origine) values ('STRAZZULLO LILIANA', 'STRLLN00D44F839G', true, 'documenti')
on conflict (codice_fiscale) do update set attivo = true;
insert into public.documenti_persone (documento_id, dipendente_id, fonte, multipla)
select s.documento_id, d.id, 'codice fiscale nel testo', false
  from public.documenti_senza_persona s join public.documenti_testo t on t.documento_id = s.documento_id
  join public.dipendenti d on d.codice_fiscale = 'STRLLN00D44F839G' and position(d.codice_fiscale in upper(t.testo)) > 0
on conflict (documento_id, dipendente_id) do nothing;
-- Michele Ceraldi non è un dipendente: le sue due CU INPS (pensione, 2015 e 2019, lette nel PDF) vanno tra i file personali.
insert into public.categorie_correzioni (documento_id, da, a, motivo)
select d.id, d.categoria, 'File personali - Michele Ceraldi', 'letto il 19/11/2026: certificazione unica INPS (pensione) intestata a Ceraldi Michele, non un dipendente (titolare: va nei dati personali)'
  from public.documenti d where d.id in ('771bf393-173d-4701-a34e-cfc0f9520aa4', '78522091-8cc2-4d61-bdca-c8a39c234313') and d.categoria = 'Personale - certificazioni uniche';
update public.documenti set categoria = 'File personali - Michele Ceraldi'
 where id in ('771bf393-173d-4701-a34e-cfc0f9520aa4', '78522091-8cc2-4d61-bdca-c8a39c234313') and categoria = 'Personale - certificazioni uniche';
