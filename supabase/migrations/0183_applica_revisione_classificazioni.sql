-- Applica le correzioni giudicate «sbagliata» nella revisione a campione (16/11/2026). Le «dubbia» non si toccano.
-- Ogni cambio è registrato in categorie_correzioni.
with n as (
  select r.documento_id id, d.categoria da, r.categoria_suggerita a, r.motivo
  from public.revisione_classificazioni r join public.documenti d on d.id = r.documento_id
  where r.giudizio = 'sbagliata' and r.categoria_suggerita is not null and r.categoria_suggerita <> d.categoria),
ins as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select id, da, a, 'revisione a campione 16/11/2026: ' || coalesce(motivo, '') from n returning documento_id)
update public.documenti d set categoria = n.a from n where n.id = d.id;

-- Difetto sistematico emerso dal campione: 74 buste paga (intestazione del libro unico «Autorizzazione numerazione unitaria») erano in «Da verificare».
with n as (
  select d.id, d.categoria da from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where t.testo ~* 'Autorizzazione numerazione unitaria' and d.categoria = 'Da verificare'),
ins as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select id, da, 'Personale - prospetti paghe', 'revisione 16/11/2026: busta paga (intestazione del libro unico) trovata in Da verificare' from n returning documento_id)
update public.documenti d set categoria = 'Personale - prospetti paghe' from n where n.id = d.id;
