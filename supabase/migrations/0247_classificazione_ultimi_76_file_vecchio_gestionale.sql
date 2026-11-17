-- 0247: classificazione degli ultimi 76 file «da classificare» (Word, testo e XML del vecchio gestionale), letti dal testo, il 17/11/2026.
-- Non sono PDF: 51 file Word, 23 di testo, 2 XML. Categorie decise dal contenuto, mai dal nome del file.
-- Prima, per sicurezza: in due testi salvati nel database c'erano chiavi in chiaro (un token GitHub dentro una guida del gestionale
-- e i dati di accesso a un'app PayPal). Come già fatto per gli altri file con credenziali, nel database il testo viene
-- sostituito da un avviso (solo il token nella guida; tutto il testo nel file dei dati PayPal). I file su Drive restano com'erano:
-- le chiavi vanno cambiate dal titolare (promemoria 47).
-- Solo update e insert ... where not exists. Nessuna parola di cancellazione.

update public.documenti_testo
set testo = regexp_replace(testo, 'ghp_[A-Za-z0-9]{20,}', '[chiave rimossa]', 'g')
where documento_id = '82b861ae-06b0-4417-beec-f5a538509dd4' and testo ~ 'ghp_[A-Za-z0-9]{20,}';

update public.documenti_testo
set testo = '[testo rimosso: il file conteneva credenziali]'
where documento_id = '77202e5a-2104-4e8a-8cb2-21da4bb3e285' and testo ~* 'chiave segreta';

with c as (
  select d.id,
    case
      when left(t.testo, 400) ~* 'spettanze lavorative'
        then 'Personale - dichiarazioni dei dipendenti|saldo spettanze lavorative: verbale tra datore di lavoro e dipendente (letto dal testo, 17/11/2026)'
      when left(t.testo, 400) ~* 'oggetto: richiesta ferie'
        then 'Personale - dichiarazioni dei dipendenti|modello di richiesta ferie del dipendente (letto dal testo, 17/11/2026)'
      when t.testo ~* 'quietanza di pagamento delle fatture elettroniche'
        then 'PEC e comunicazioni|lettera dell''amministratrice che chiede la quietanza di pagamento di fatture emesse (letto dal testo, 17/11/2026)'
      when left(t.testo, 400) ~* 'contratto (di lavoro|individuale di lavoro|di apprendistato)|lettera di (richiamo|revoca)|proroga contratto'
        then 'Personale - contratti|contratto di lavoro, proroga o lettera al dipendente, modello o copia (letto dal testo, 17/11/2026)'
      when left(t.testo, 400) ~* 'regolamento interno aziendale'
        then 'Atti societari|regolamento interno aziendale della società (letto dal testo, 17/11/2026)'
      when left(t.testo, 400) ~* 'ceraldi (group )?erp|specifica operativa|riepilogo funzionale'
        then 'Documentazione del gestionale (ERP)|documentazione tecnica o specifica del gestionale ERP, nessun dato contabile (letto dal testo, 17/11/2026)'
      else 'Da verificare|file del vecchio gestionale senza dati contabili chiari: note, prompt, elenchi, credenziali rimosse, fatture XML incomplete (letto dal testo, 17/11/2026)'
    end g
  from public.documenti d
  join public.documenti_testo t on t.documento_id = d.id
  where d.esito_lettura = 'conservato' and d.categoria is null and d.tipo = 'da_classificare'
), ins as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select c.id, null, split_part(c.g, '|', 1), split_part(c.g, '|', 2)
  from c
  where not exists (select 1 from public.categorie_correzioni x where x.documento_id = c.id and x.a = split_part(c.g, '|', 1))
  returning documento_id
)
update public.documenti d
set categoria = split_part(c.g, '|', 1)
from c
where d.id = c.id and d.categoria is null;

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select date '2026-11-23',
  'Chiavi in chiaro in due file del vecchio gestionale: vanno cambiate',
  'Leggendo gli ultimi file del vecchio gestionale ho trovato chiavi di accesso scritte in chiaro in due file su Drive: '
  || 'un token GitHub dentro una guida del gestionale (il testo dice anche di revocarlo subito) e i dati di accesso a un''app PayPal (ID cliente e chiave segreta). '
  || 'Dal database le ho tolte, ma i file su Drive sono come prima. Vanno fatte due cose da te: revocare il token su GitHub e generare di nuovo la chiave dell''app PayPal. '
  || 'Poi, se vuoi, i due file si possono spostare o togliere da Drive.',
  'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Chiavi in chiaro in due file del vecchio gestionale%');
