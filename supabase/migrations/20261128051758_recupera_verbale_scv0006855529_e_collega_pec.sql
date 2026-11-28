-- Il plico già archiviato contiene il verbale alla pagina 5 e la relazione di notifica alla pagina 4.
insert into public.documenti_testo (documento_id,testo,pagine)
select d.id, $estratto$
Centro Nazionale Accertamento Infrazioni - Roma
Verbale di contestazione SCV0006855529, Registro Generale 5382251.
Targa GE911SC. Infrazione art. 142/8 del 09/03/2022, ore 15:31:14, A56, comune di Pozzuoli.
Obbligato in solido: Ceraldi Group S.r.l. Verbale redatto il 14/03/2022.
La relazione riporta la spedizione postale del 16/03/2022. Data di ricezione da verificare.
Importi stampati nella relazione: Euro 132,58 entro 5 giorni, Euro 184,48 entro 60 giorni, spese Euro 11,48.
Codice obbligazione 800001000589129607.
Decurtazione di 3 punti. La relazione richiede la comunicazione dei dati del conducente.
$estratto$, 5
from public.documenti d
where d.sha256='35b89274c6ba4df81e4d445469272642b5a050dfaf947d49385e8d76cffacf5e'
on conflict (documento_id) do nothing;

insert into public.verbali_letti
  (documento_id,sottotipo,numero_verbale,numero_registro,targa,data_verbale,data_violazione,
   ente,articolo,intestatario,importo_5gg,importo_60gg,importo_spese,completo)
select t.documento_id,'verbale di accertamento','SCV0006855529','5382251','GE911SC',
  date '2022-03-14',date '2022-03-09','Polizia Stradale - CNAI Roma','Art. 142/8','CERALDI GROUP SRL',
  132.58,184.48,11.48,true
from public.documenti_testo t
join public.documenti d on d.id=t.documento_id
where d.sha256='35b89274c6ba4df81e4d445469272642b5a050dfaf947d49385e8d76cffacf5e'
on conflict (documento_id) do nothing;

update public.documenti d
set categoria='Verbali e sanzioni', sottotipo='verbale di accertamento', letto_il=now()
from public.verbali_letti v
where d.id=v.documento_id and v.numero_verbale='SCV0006855529'
 and d.sha256='35b89274c6ba4df81e4d445469272642b5a050dfaf947d49385e8d76cffacf5e' and d.categoria='Da eliminare - Scansioni senza testo';

create or replace view public.verbali_pec_adempimenti
with (security_invoker=true) as
with fonti as (
  select m.message_id, m.oggetto, m.data,
    case
      when m.oggetto ~* '^(consegna|avvenuta consegna|posta certificata: (consegna|avvenuta consegna))' then 'consegnata'
      when m.oggetto ~* 'avvenuta protocollazione' then 'protocollata'
      when m.oggetto ~* '^(accettazione|posta certificata: accettazione)' then 'accettata'
    end stato,
    left(coalesce(m.testo, ''), 2800) corpo
  from public.posta_messaggi m
  where m.mittente ~* 'posta-certificata@'
    and m.oggetto ~* '(dati (del )?conducente|decurtazione punti|punti patente)'
), riferimenti as (
  select f.*,
    regexp_replace(upper(concat_ws(' ', f.oggetto, inviata.oggetto, left(inviata.testo, 1600))),
      '([A-Z]{1,5})[[:space:]/-]+([0-9]{6,})', '\1\2', 'g') testo_identificativi
  from fonti f
  left join public.posta_messaggi inviata on
    lower(trim(both '<>' from inviata.message_id)) = lower(
      substring(f.corpo from '(?i)Identificativo del messaggio:[[:space:]]*<?([^[:space:]<>]+@[^[:space:]<>]+)'))
    and inviata.mittente ilike '%ceraldigroupsrl@legalmail.it%'
  where f.stato is not null
)
select r.message_id, r.oggetto, r.data, r.stato,
  case when corrispondenze.n = 1 then corrispondenze.numero end numero_collegato,
  (regexp_match(r.testo_identificativi, 'VERBALE[[:space:]]+(?:N[.]?[[:space:]]*)?([A-Z]{0,5}[0-9]{6,14})([^A-Z0-9]|$)'))[1] numero_citato
from riferimenti r
left join lateral (
  select count(*) n, min(v.numero) numero
  from (
    select v.numero
    from public.verbali_iter_operativo v
    where length(regexp_replace(upper(v.numero),'[^A-Z0-9]','','g')) between 7 and 24
      and r.data >= coalesce(v.data_notifica, v.data_violazione)
      and r.testo_identificativi ~ ('(^|[^A-Z0-9])' || regexp_replace(upper(v.numero),'[^A-Z0-9]','','g') || '([^A-Z0-9]|$)')
  ) v
) corrispondenze on true;

