-- Eventi del rapporto di lavoro letti dai documenti già nel database (regole «Rapporti di lavoro», 06/11/2026):
--  • ricevute UNILAV «Comunicazione Obbligatoria Unificato»: assunzione (con eventuale data fine), proroga (data fine proroga), trasformazione, cessazione (data cessazione + motivo);
--  • «Modulo Recesso Rapporto di Lavoro»: dimissioni, risoluzione consensuale, revoca; il rapporto finisce il giorno prima della Data Decorrenza.
-- Il lavoratore si abbina SOLO dal codice fiscale scritto nel documento. Nessun dato inventato: un campo non letto resta vuoto.
-- La vista serve alla pagina Personale › Cedolini per spiegare i mesi senza cedolino (non in forza / fine rapporto / documento mancante).
create or replace view public.rapporto_eventi with (security_invoker = true) as
with t as (
  select d.id as documento_id, d.nome_file, regexp_replace(x.testo, '\s+', ' ', 'g') as x,
         (select p.drive_id from public.documenti_posizioni p where p.documento_id = d.id order by p.id limit 1) as drive_id
  from public.documenti d
  join public.documenti_testo x on x.documento_id = d.id
  where d.tipo not in ('cedolino', 'cedolino_pregresso', 'fattura_xml', 'f24', 'estratto_conto', 'corrispettivo_xml', 'dichiarazione_770')
    and (x.testo ~* 'Comunicazione Obbligatoria Unificato' or x.testo ~* 'Modulo Recesso Rapporto di Lavoro')
), u as (
  select documento_id, nome_file, drive_id,
         (regexp_match(x, 'Sezione 2 - Lavoratore Codice fiscale ([A-Z0-9]{16})'))[1] as cf,
         case when x ~ 'Dati Cessazione' then 'cessazione' when x ~ 'Sezione 5 - Proroga' then 'proroga'
              when x ~ 'Dati Trasformazione' then 'trasformazione' when x ~ 'Sezione 4 - Inizio' then 'assunzione' else 'altro' end as evento,
         (regexp_match(x, 'Data inizio (\d{2}/\d{2}/\d{4})'))[1] as inizio,
         case when x ~ 'Dati Cessazione' then (regexp_match(x, 'Data cessazione (\d{2}/\d{2}/\d{4})'))[1]
              when x ~ 'Sezione 5 - Proroga' then (regexp_match(x, 'Data fine proroga (\d{2}/\d{2}/\d{4})'))[1]
              else (regexp_match(x, 'Data fine (\d{2}/\d{2}/\d{4})'))[1] end as fine,
         (regexp_match(x, 'Motivo cessazione ([A-Z]{1,3} - [A-Za-zÀ-ú ]+?) Sezione'))[1] as motivo,
         (regexp_match(x, 'Data invio (\d{2}/\d{2}/\d{4})'))[1] as invio,
         null::text as decorrenza
  from t where x ~* 'Comunicazione Obbligatoria Unificato'
), r as (
  select documento_id, nome_file, drive_id,
         (regexp_match(x, 'Lavoratore Codice Fiscale ([A-Z0-9]{16})'))[1] as cf,
         case when (regexp_match(x, 'Tipo Comunicazione (.+?) Sezione'))[1] ~* 'revoca' then 'revoca'
              when (regexp_match(x, 'Tipo Comunicazione (.+?) Sezione'))[1] ~* 'consensual' then 'risoluzione'
              when (regexp_match(x, 'Tipo Comunicazione (.+?) Sezione'))[1] ~* 'dimission' then 'dimissioni'
              else 'recesso_da_verificare' end as evento,
         (regexp_match(x, 'Data Inizio (\d{2}/\d{2}/\d{4})'))[1] as inizio,
         null::text as fine,
         (regexp_match(x, 'Tipo Comunicazione (.+?) Sezione'))[1] as motivo,
         (regexp_match(x, 'Data Trasmissione (\d{2}/\d{2}/\d{4})'))[1] as invio,
         (regexp_match(x, 'Data Decorrenza (\d{2}/\d{2}/\d{4})'))[1] as decorrenza
  from t where x ~* 'Modulo Recesso Rapporto di Lavoro'
), tutti as (select * from u union all select * from r)
select distinct on (cf, evento, inizio, fine, decorrenza)
       documento_id, nome_file, drive_id, cf, evento,
       to_date(inizio, 'DD/MM/YYYY') as data_inizio,
       case when evento in ('dimissioni', 'risoluzione') and decorrenza is not null then to_date(decorrenza, 'DD/MM/YYYY') - 1
            else to_date(fine, 'DD/MM/YYYY') end as data_fine,
       to_date(decorrenza, 'DD/MM/YYYY') as data_decorrenza,
       to_date(invio, 'DD/MM/YYYY') as data_invio,
       motivo
from tutti
where cf is not null and evento <> 'altro'
order by cf, evento, inizio, fine, decorrenza, documento_id;
revoke all on public.rapporto_eventi from anon;
grant select on public.rapporto_eventi to authenticated;
