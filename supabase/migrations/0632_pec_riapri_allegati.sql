-- 0632 (23/11/2026, titolare): la lettura della posta (posta-parole v6) ora apre le email dentro le email
-- (PEC: postacert.eml; inoltri come .eml) e scarica in «00 DA LEGGERE» anche i loro allegati, che poi legge il lettore dei documenti.
-- Le email con un .eml allegato già lette prima di v6 si rimettono in coda (uid vuoto, tentativi a zero): al giro dopo
-- si riaprono; gli allegati già scaricati non si ripetono (stessa impronta), si aggiungono solo quelli interni.
update public.posta_messaggi m set uid = null, tentativi = 0,
  nota = coalesce(m.nota || ' · ', '') || 'riaperta il 23/11/2026 per gli allegati dentro la PEC'
where exists (select 1 from public.posta_allegati a where a.message_id = m.message_id and a.nome ilike '%.eml')
  and m.uid is not null;

update public.fonti_dati set
  si_legge_da = si_legge_da || ' Le PEC (postacert.eml) e le email allegate (.eml) si aprono: i loro allegati si scaricano in «00 DA LEGGERE» come gli altri (posta-parole v6, 0632).',
  aggiornato_il = now()
where chiave = 'posta' and si_legge_da not like '%postacert.eml%';
