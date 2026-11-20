-- 0518: due domande per il titolare dalle pagine nuove del 20/11/2026: ritenute d'acconto di agosto e ottobre 2026; indirizzo incompleto del mittente Studio Ferrantini. Solo testo. Nessun drop, nessuna cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-27', 'Ritenute d''acconto: agosto e ottobre 2026 senza versamento F24 1040 (20/11/2026)',
  'Pagina «Ritenute» (#/s6/ritenute). Agosto 2026: ritenute di 520,00 € (Marotta FPR 31/26 310,00 + Ferrantini FPR 105/26 210,00) ma il modello F24 prevede solo 310,00 € e non c''è nessun versamento (scadenza 16/09/2026). Ottobre 2026: ritenuta di 210,00 € (Ferrantini FPR 122/26, pagata il 20/10) da versare entro il 16/11/2026: nessun modello e nessun versamento trovato. Domanda: il commercialista le ha già versate (e manca la quietanza) o vanno versate con il ravvedimento? Chiedere al commercialista le quietanze F24 codice 1040 di agosto e ottobre.',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Ritenute d''acconto: agosto e ottobre 2026%');
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-27', 'Posta: indirizzo incompleto «f.ferrantini@» tra i mittenti attendibili (20/11/2026)',
  'Pagina «Mittenti email attendibili» (#/s10/mittenti). Il mittente n. 12 «f.ferrantini@» (Studio Ferrantini, buste paga) è attivo ma l''indirizzo è incompleto; quello completo «f.ferrantini@email.it» (n. 3) è spento. Domanda: correggo il n. 12 in «f.ferrantini@email.it» e lo lascio attivo? (Oggi la posta dello Studio arriva anche da grazia.studioferrantini@email.it, attivo.)',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Posta: indirizzo incompleto «f.ferrantini@»%');
