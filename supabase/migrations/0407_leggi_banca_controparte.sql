-- Controparte dei bonifici letta bene (19/11/2026). Sul database: 0407, 0407b, 0407c, 0407d, 0407e.
-- Errore trovato: nel lettore `leggi_banca` la ricerca della controparte aveva un «?» prima del pezzo «il più corto possibile»;
-- in PostgreSQL questo rende ingorda tutta l'espressione, quindi veniva preso tutto fino all'ULTIMO «IBAN / VIA / PIAZZA / CAP»
-- (ricevute Banco BPM) o all'ultimo «Banca / Filiale / IBAN» (bonifici online): nella controparte finivano indirizzi, IBAN e date.

-- 1) Ricevute di bonifico del Banco BPM.
-- Nel PDF il blocco della controparte (nome e indirizzo, su più righe) sta tra «RIF. OPERAZIONE» e «IBAN BENEFICIARIO»
-- ed è spezzato dalla scritta «REGISTRIAMO A VOSTRO … DI:»; nelle ricevute vecchie è mescolato con l'intestatario del conto.
-- La controparte è l'altro soggetto, non l'intestatario. L'intestatario si legge nell'intestazione della ricevuta;
-- nelle ricevute del vecchio formato si ricava dal numero del conto (5462 e 5627: la società, come in tabella conti;
-- 5459: Ceraldi Vincenzo, letto nelle intestazioni delle ricevute nuove; 5471: Ceraldi Valerio, letto in una disposizione CBILL).
create or replace function public.controparte_ricevuta_bpm(x text) returns text language plpgsql immutable set search_path to '' as $function$
declare s text; n text; v_conto text; v_int text; v_soc constant text := 'CERALDI GROUP S\.?R\.?L\.?'; aveva_societa boolean; aveva_int boolean;
begin
  s := substring(x from 'RIF\. OPERAZIONE (.*)$');
  if s is null then return null; end if;
  v_conto := substring(x from 'SUL CONTO CORRENTE N\. 01788 0*(\d{4})\M');
  v_int := btrim(substring(x from '^BONIFICO:? RICEVUTA PER (?:ORDINANTE|BENEFICIARIO) 06009 01788 (?:Indirizzodispedizione )?([A-Za-z.'' ]{3,60}?) (?:PIAZZA|VIA) '));
  if v_int is null then
    v_int := case v_conto when '5462' then 'CERALDI GROUP S.R.L.' when '5627' then 'CERALDI GROUP S.R.L.' when '5459' then 'CERALDI VINCENZO' when '5471' then 'CERALDI VALERIO' end;
  end if;
  s := (regexp_split_to_array(s, ' ?(IBAN BENEFICIARIO|presso |SUL CONTO CORRENTE|IL SEGUENTE BONIFICO)'))[1];
  s := regexp_replace(s, 'REGISTRIAMO A VOSTRO (CREDITO PER CONTO|DEBITO A FAVORE) DI: ?', ' ');
  s := regexp_replace(s, '\m06009 01788\M', ' ', 'g');
  s := regexp_replace(s, 'Indirizzodispedizione', ' ', 'g');
  s := btrim(regexp_replace(s, '\s+', ' ', 'g'));
  -- identificativi dell'operazione in testa (parole di almeno 8 caratteri con cifre dentro), fino a due
  s := regexp_replace(s, '^(?=\S*\d)[0-9A-Za-z-]{8,}( |$)', '');
  s := regexp_replace(s, '^(?=\S*\d)[0-9A-Za-z-]{8,}( |$)', '');
  -- il nome finisce dove comincia l'indirizzo
  n := (regexp_split_to_array(' ' || s || ' ', ' (VIA|V\.LE|VIALE|PIAZZA|P\.ZZA|P\.ZA|PIAZZALE|CORSO|C\.SO|STRADA|LARGO|LOC\.|LOCALITA|BOULEVARD|CONTRADA|TRAVERSA|VICO|[0-9]{5}) ', 'i'))[1];
  n := btrim(regexp_replace(n, '\s+', ' ', 'g'));
  aveva_societa := n ~* v_soc;
  -- si toglie l'intestatario del conto, una volta sola
  if v_int ~* ('^' || v_soc || '$') or v_int is null then
    aveva_int := aveva_societa;
    n := regexp_replace(n, v_soc, ' ', 'i');
    n := regexp_replace(n, '\mCeraldi Group srl\M', ' ', 'i');
  else
    aveva_int := position(lower(v_int) in lower(n)) > 0;
    if aveva_int then n := overlay(n placing ' ' from position(lower(v_int) in lower(n)) for length(v_int)); end if;
  end if;
  n := btrim(regexp_replace(n, '\s+', ' ', 'g'), ' ,-/');
  if n = '' and aveva_int then n := coalesce(v_int, 'CERALDI GROUP S.R.L.'); end if;   -- giroconto tra conti dello stesso intestatario
  return nullif(left(n, 200), '');
end $function$;

-- 2) Bonifici online (tre impaginazioni): il nome finisce alla prima etichetta che segue
create or replace function public.controparte_bonifico_online(x text) returns text language plpgsql immutable set search_path to '' as $function$
declare s text;
begin
  s := coalesce(substring(x from 'Dati beneficiario (?:Ragione sociale|Nome beneficiario):? (.*)$'),
                substring(x from 'Dati Bonifico Beneficiario:? (.*)$'),
                substring(x from 'Beneficiario Intestato a: (.*)$'));
  if s is null then return null; end if;
  s := (regexp_split_to_array(s, ' (Banca|Filiale|IBAN|Importo|Indirizzo|Tipologia bonifico|Data esecuzione)\M'))[1];
  return nullif(btrim(left(s, 200), ' ,-'), '');
end $function$;

-- 3) Il lettore usa le due funzioni: si riscrive partendo dalla sua definizione, cambiando solo le due righe della controparte.
--    Chi ricrea `leggi_banca` deve tenere queste due chiamate.
do $$
declare def text; nuova text;
begin
  def := pg_get_functiondef('public.leggi_banca'::regproc);
  if def like '%controparte_ricevuta_bpm%' then return; end if;
  nuova := regexp_replace(def, 'when ''ricevuta_bonifico_banco_bpm'' then substring\(n\.x from ''A \(\?:FAVORE[^\n]*', 'when ''ricevuta_bonifico_banco_bpm'' then public.controparte_ricevuta_bpm(n.x)');
  nuova := regexp_replace(nuova, 'when ''bonifico_online'' then coalesce\(substring\(n\.x from ''Dati beneficiario[^\n]*', 'when ''bonifico_online'' then public.controparte_bonifico_online(n.x)');
  if nuova not like '%public.controparte_ricevuta_bpm(n.x)%' or nuova not like '%public.controparte_bonifico_online(n.x)%' then
    raise exception 'leggi_banca è cambiata: riscrittura non applicata';
  end if;
  execute nuova;
end $$;

-- 4) Dati già letti: solo la controparte dei due tipi, il resto non si tocca
update public.banca_documenti_letti b
   set controparte = case b.sottotipo when 'ricevuta_bonifico_banco_bpm' then public.controparte_ricevuta_bpm(regexp_replace(t.testo, '\s+', ' ', 'g'))
                                      else public.controparte_bonifico_online(regexp_replace(t.testo, '\s+', ' ', 'g')) end
from public.documenti_testo t
where t.documento_id = b.documento_id and b.sottotipo in ('ricevuta_bonifico_banco_bpm', 'bonifico_online')
  and b.controparte is distinct from case b.sottotipo when 'ricevuta_bonifico_banco_bpm' then public.controparte_ricevuta_bpm(regexp_replace(t.testo, '\s+', ' ', 'g'))
                                      else public.controparte_bonifico_online(regexp_replace(t.testo, '\s+', ' ', 'g')) end;
