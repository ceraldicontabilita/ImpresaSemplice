-- 0244: fascicolo dei tributi: la dichiarazione 770 non può esserci prima del termine di presentazione.
-- Decisione del titolare (16/11/2026): per i tributi dell'anno in corso (e finché il termine non è chiuso) la fonte originaria
-- (modello 770 / certificazione) non è «mancante»: non esiste ancora. Il primo controllo è agganciare l'F24 del commercialista
-- alle quietanze (dovuto provvisorio contro pagato, ravvedimento). Se sono corretti e/o ravveduti la dichiarazione non dovrebbe dare problemi.
-- La fonte si chiede (da cassetto fiscale o commercialista) solo DOPO la chiusura dei termini di presentazione.
-- Termine del 770 per l'anno d'imposta X: 31 ottobre dell'anno X+1, spostato al primo giorno utile (sabato, domenica, 1 novembre).
-- Prova: 770/2026 (anno d'imposta 2025) 31/10/2026 = sabato, 1/11 festa → 02/11/2026, come pubblicato dalle fonti di settore.
-- Valida solo per i codici la cui fonte è il 770 o la certificazione (compresa addizionali); IRAP, IRES e IVA restano come prima.
-- Nessuna parola di cancellazione: solo create or replace.

create or replace function public.termine_dichiarazione_770(p_anno_dichiarazione integer)
returns date
language plpgsql
immutable
set search_path to ''
as $function$
declare d date;
begin
  if p_anno_dichiarazione is null then return null; end if;
  d := make_date(p_anno_dichiarazione, 10, 31);
  while extract(isodow from d) >= 6 or (extract(month from d) = 11 and extract(day from d) = 1) loop
    d := d + 1;
  end loop;
  return d;
end
$function$;

comment on function public.termine_dichiarazione_770(integer) is
  'Termine di presentazione del 770 dell''anno indicato: 31 ottobre, spostato al primo giorno utile (sabato, domenica, 1 novembre).';

-- Termine di presentazione della fonte attesa per un tributo (anno d'imposta = anno del tributo). Vuoto se non è un 770/certificazione.
create or replace function public.tributo_termine_fonte(p_sezione text, p_codice text, p_anno integer)
returns date
language sql
immutable
set search_path to ''
as $function$
  select case
    when p_anno is null then null
    when public.tributo_fonte_attesa(p_sezione, p_codice) like 'modello 770%'
      then public.termine_dichiarazione_770(p_anno + 1)
    else null
  end
$function$;

create or replace view public.tributi_fascicolo with (security_invoker = true) as
 SELECT v.sezione,
    v.codice,
    v.natura,
    v.anno,
    v.mese,
    v.stato,
    v.dovuto,
    v.pagato,
    v.residuo,
    v.compensato,
    v.sanzione,
    v.ravvedimento AS ravvedimento_rilevato,
    v.protocolli,
    v.fonte_dovuto,
    tributo_fonte_attesa(v.sezione, v.codice) AS fonte_attesa,
    v.pagato IS NOT NULL AS f24_presente,
    COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text AS dichiarazione_presente,
    COALESCE(ec.tutte, false) AS estratto_presente,
    COALESCE(fa.fonte_stato, 'mancante'::text) AS fonte_stato,
    fa.via,
    fa.documento,
    fa.nota AS nota_fascicolo,
    COALESCE(fa.ravvedimento, false) AS ravvedimento_registrato,
    fa.sanzione AS ravv_sanzione,
    fa.interessi AS ravv_interessi,
    fa.ravvedimento_nota,
        CASE
            WHEN v.natura <> 'tributo'::text THEN 'Non è un tributo: nessun controllo di fonte'::text
            WHEN v.stato = 'Credito in compensazione'::text THEN 'Credito in compensazione'::text
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text)
                 AND NOT (tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL AND current_date <= tributo_termine_fonte(v.sezione, v.codice, v.anno))
                 THEN 'Manca la fonte originaria'::text
            WHEN v.pagato IS NULL THEN 'Manca la quietanza F24'::text
            WHEN NOT COALESCE(ec.tutte, false) THEN 'Manca la riga di estratto conto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato < (v.dovuto - 0.005) THEN 'Pagamento inferiore al dovuto'::text
            WHEN v.dovuto IS NOT NULL AND v.pagato > (v.dovuto + 0.005) AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'Pagamento maggiore: controllare il ravvedimento'::text
            WHEN v.stato = 'Pagato in ritardo'::text AND NOT (v.ravvedimento OR COALESCE(fa.ravvedimento, false)) THEN 'In ritardo senza ravvedimento registrato'::text
            WHEN v.dovuto IS NULL THEN 'Manca il dovuto'::text
            WHEN NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text) THEN 'Corretto e pagato: dichiarazione non ancora dovuta'::text
            ELSE 'Corretto, controllato e pagato'::text
        END AS esito,
    tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_termine,
    NOT (COALESCE(v.righi_770, 0::bigint) > 0 OR COALESCE(fa.fonte_stato, 'mancante'::text) = 'caricata'::text)
      AND tributo_termine_fonte(v.sezione, v.codice, v.anno) IS NOT NULL
      AND current_date <= tributo_termine_fonte(v.sezione, v.codice, v.anno) AS fonte_non_ancora_dovuta
   FROM tributi_dovuto_versato v
     LEFT JOIN tributi_fascicoli fa ON fa.sezione = v.sezione AND fa.codice = v.codice AND fa.anno_k = COALESCE(v.anno, 0) AND fa.mese_k = COALESCE(v.mese, 0)
     LEFT JOIN LATERAL ( SELECT bool_and((EXISTS ( SELECT 1
                   FROM movimenti_banca m
                  WHERE m.importo = (- (f.totale_debito - f.totale_credito)) AND m.descrizione ~~* (('%DATA INCASSO '::text || to_char(f.data_versamento::timestamp with time zone, 'DD/MM/YYYY'::text)) || '%'::text)))) AS tutte
           FROM f24 f
          WHERE f.protocollo = ANY (v.protocolli)) ec ON true;
