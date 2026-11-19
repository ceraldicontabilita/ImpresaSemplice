-- 0398: codice fiscale letto per tutti gli F24 e separati anche gli ultimi modelli di persone (19/11/2026).
-- Titolare: «Sì, separa anche quelli e leggi i 112». Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Risultato: 0 versamenti e 0 modelli senza codice fiscale; nelle pagine dell'azienda resta solo 04523831214 (972 versamenti, 336 modelli); personali: 9 versamenti e 58 modelli.
insert into public.f24_intestatari_personali (codice_fiscale, nome, nota) values
 ('PNAGPP58D48F839K', 'PANE GIUSEPPINA', 'Titolare ok 19/11/2026: modelli di persone separati dall''azienda'),
 ('CRLVCN74L15F839W', 'CERALDI VINCENZO', 'Titolare ok 19/11/2026: modelli di persone separati dall''azienda')
on conflict (codice_fiscale) do nothing;
update public.f24 f set codice_fiscale = x.cf
  from (select f2.id,
          coalesce(
            case when replace((regexp_match(t.testo, 'CODICE FISCALE\s*\n?\s*((?:[0-9A-Z] ?){11,17})'))[1], ' ', '') ~ '^(\d{11}|[A-Z]{6}\d{2}[A-EHLMPRST]\d{2}[A-Z]\d{3}[A-Z])$'
                 then replace((regexp_match(t.testo, 'CODICE FISCALE\s*\n?\s*((?:[0-9A-Z] ?){11,17})'))[1], ' ', '') end,
            case when upper(regexp_replace(t.testo, '\s', '', 'g')) ~ '04523831214' then '04523831214' end) cf
          from public.f24 f2 join public.documenti_testo t on t.documento_id = f2.documento_id where f2.codice_fiscale is null) x
 where f.id = x.id and x.cf is not null;
update public.f24_modelli m set codice_fiscale = '04523831214'
  from public.documenti_testo t
 where t.documento_id = m.documento_id and m.codice_fiscale is null
   and upper(regexp_replace(t.testo, '\s', '', 'g')) ~ '04523831214'
   and upper(regexp_replace(t.testo, '\s', '', 'g')) !~ '[A-Z]{6}\d{2}[A-EHLMPRST]\d{2}[A-Z]\d{3}[A-Z]';
update public.f24 set personale = true where personale = false and codice_fiscale in (select codice_fiscale from public.f24_intestatari_personali);
update public.f24_modelli set personale = true where personale = false and codice_fiscale in (select codice_fiscale from public.f24_intestatari_personali);
-- lettura futura del codice fiscale nelle copie sportello
do $do$ declare s text; a text; b text; begin
  s := pg_get_functiondef('public.carica_f24_sportello(uuid)'::regprocedure);
  a := $q$v_cf := replace(substring(t from 'CODICE FISCALE ([0-9A-Z ]{11,40})\n'), ' ', '');$q$;
  b := $q$v_cf := replace(substring(t from 'CODICE FISCALE ([0-9A-Z ]{11,40})\n'), ' ', '');
  if v_cf is null or v_cf !~ '^(\d{11}|[A-Z]{6}\d{2}[A-EHLMPRST]\d{2}[A-Z]\d{3}[A-Z])$' then
    v_cf := replace((regexp_match(t, 'CODICE FISCALE\s*\n?\s*((?:[0-9A-Z] ?){11,17})'))[1], ' ', '');
    if v_cf is null or v_cf !~ '^(\d{11}|[A-Z]{6}\d{2}[A-EHLMPRST]\d{2}[A-Z]\d{3}[A-Z])$' then
      v_cf := case when upper(regexp_replace(t, '\s', '', 'g')) ~ '04523831214' then '04523831214' else null end;
    end if;
  end if;$q$;
  if position(a in s) > 0 and position(b in s) = 0 then execute replace(s, a, b); end if;
end $do$;
