-- 0385: lettura delle stampe «BILANCIO 4 SEZIONI» 2017, 2019 e 2021 dalle colonne del PDF (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- 1) bilancio4_importa(documento, righe): funzione chiamabile solo dalla funzione di servizio «bilanci-importa». Salva le righe solo se la somma dei conti principali
--    (attività, passività, costi, ricavi) coincide con i totali stampati nel documento (letti da documenti_testo): stesso controllo di bilancio4_leggi.
-- 2) piano_dei_conti_elenco separa l'impianto dei conti: «precedente» (stampe fino al 2019: codici come 11, 13, 31, 41) e «attuale» (dal 2021: 03, 05, 19, 23): lo stesso codice ha significati diversi.
-- I dati delle tre stampe sono stati caricati con strumenti/bilancio_pdf (lettura con pdftotext -layout) e la funzione bilanci-importa; la chiave temporanea è stata riportata a vuota.
-- Esito: 2017 (201 conti), 2019 (206) e 2021 (240) quadrano coi totali stampati; con le altre cinque ora le stampe lette sono otto.

create or replace function public.bilancio4_importa(p_documento uuid, p_righe jsonb) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare v_testo text; testo_n text; blocco_p text; blocco_e text; nums_p numeric[]; nums_e numeric[]; tot_sx_p numeric; tot_dx_p numeric; tot_sx_e numeric; tot_dx_e numeric; v_conti integer; v_es integer; v_al date; v_st date; v_utile numeric; quadra boolean;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'accesso non consentito'; end if;
  select tt.testo into v_testo from public.documenti_testo tt where tt.documento_id = p_documento and tt.testo ~ 'BILANCIO 4 SEZIONI';
  if v_testo is null then raise exception 'il documento non è una stampa a 4 sezioni'; end if;
  testo_n := regexp_replace(v_testo, '\s+', ' ', 'g');
  blocco_p := substring(testo_n from 'Totale Attivit.*?Totale a pareggio'); blocco_e := substring(testo_n from 'Totale Costi.*?Totale a pareggio');
  nums_p := array(select public.bilancio4_numero(m[1]) from regexp_matches(coalesce(blocco_p, ''), '(\d+(?:\.\d{3})*,\d{2})', 'g') m);
  nums_e := array(select public.bilancio4_numero(m[1]) from regexp_matches(coalesce(blocco_e, ''), '(\d+(?:\.\d{3})*,\d{2})', 'g') m);
  select coalesce(sum(x.fi) filter (where x.sezione = 'patrimoniale' and x.lato = 'sx' and x.livello = 1), 0), coalesce(sum(x.fi) filter (where x.sezione = 'patrimoniale' and x.lato = 'dx' and x.livello = 1), 0),
         coalesce(sum(x.fi) filter (where x.sezione = 'economico' and x.lato = 'sx' and x.livello = 1), 0), coalesce(sum(x.fi) filter (where x.sezione = 'economico' and x.lato = 'dx' and x.livello = 1), 0), count(*)
    into tot_sx_p, tot_dx_p, tot_sx_e, tot_dx_e, v_conti from jsonb_to_recordset(p_righe) as x(riga integer, lato text, sezione text, codice text, livello integer, descrizione text, nr numeric, rt numeric, fi numeric);
  quadra := v_conti > 0 and tot_sx_p = any(nums_p) and tot_dx_p = any(nums_p) and tot_sx_e = any(nums_e) and tot_dx_e = any(nums_e);
  if not quadra then raise exception 'non quadra con i totali stampati: % % % %', tot_sx_p, tot_dx_p, tot_sx_e, tot_dx_e; end if;
  v_es := coalesce((regexp_match(v_testo, 'ESERCIZIO\s+(20\d{2})'))[1]::integer, (regexp_match(v_testo, 'BOZZA DI BILANCIO AL\s+\d{2}/\d{2}/(\d{4})'))[1]::integer);
  v_al := coalesce(to_date((regexp_match(v_testo, 'dal\s+al\s+(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'), to_date((regexp_match(v_testo, 'DAL\s+\d{2}/\d{2}/\d{4}\s+AL\s+(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'), case when v_es is not null then make_date(v_es, 12, 31) end);
  v_es := coalesce(v_es, extract(year from v_al)::integer);
  v_st := to_date((regexp_match(v_testo, 'Data\s+di\s+stampa\s+(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
  v_utile := public.bilancio4_numero((regexp_match(testo_n, 'Utile del periodo (\d+(?:\.\d{3})*,\d{2})'))[1]);
  insert into public.bilanci_4sezioni (documento_id, esercizio, periodo_al, data_stampa, tot_attivita, tot_passivita, tot_costi, tot_ricavi, utile, n_conti, ambigue, quadra, note, letto_il)
  values (p_documento, v_es, v_al, v_st, tot_sx_p, tot_dx_p, tot_sx_e, tot_dx_e, v_utile, v_conti, 0, true, 'quadra con i totali stampati (lettura dalle colonne del PDF)', now())
  on conflict (documento_id) do update set esercizio = excluded.esercizio, periodo_al = excluded.periodo_al, data_stampa = excluded.data_stampa, tot_attivita = excluded.tot_attivita, tot_passivita = excluded.tot_passivita,
    tot_costi = excluded.tot_costi, tot_ricavi = excluded.tot_ricavi, utile = excluded.utile, n_conti = excluded.n_conti, ambigue = 0, quadra = true, note = excluded.note, letto_il = now();
  insert into public.bilancio_conti (documento_id, sezione, riga, lato, codice, livello, descrizione, saldo_non_rettificato, rettifiche, saldo_finale)
  select p_documento, x.sezione, x.riga, x.lato, x.codice, x.livello, x.descrizione, x.nr, x.rt, x.fi from jsonb_to_recordset(p_righe) as x(riga integer, lato text, sezione text, codice text, livello integer, descrizione text, nr numeric, rt numeric, fi numeric)
  on conflict (documento_id, sezione, riga, lato) do update set codice = excluded.codice, livello = excluded.livello, descrizione = excluded.descrizione, saldo_non_rettificato = excluded.saldo_non_rettificato, rettifiche = excluded.rettifiche, saldo_finale = excluded.saldo_finale;
  return jsonb_build_object('conti', v_conti, 'esercizio', v_es, 'periodo_al', v_al, 'tot_attivita', tot_sx_p, 'tot_passivita', tot_dx_p, 'tot_costi', tot_sx_e, 'tot_ricavi', tot_dx_e);
end $f$;

create or replace view public.piano_dei_conti_elenco with (security_invoker = true) as
select distinct on (i.impianto, c.sezione, c.codice, c.lato) c.sezione, c.codice, c.lato, c.livello, c.descrizione,
       b.esercizio as ultimo_esercizio, b.periodo_al as ultimo_periodo, c.saldo_finale as ultimo_saldo,
       (select array_agg(distinct b2.esercizio order by b2.esercizio) from public.bilancio_conti c2 join public.bilanci_4sezioni b2 on b2.documento_id = c2.documento_id
         where c2.sezione = c.sezione and c2.codice = c.codice and (case when b2.esercizio <= 2019 then 'precedente' else 'attuale' end) = i.impianto) as anni,
       i.impianto
  from public.bilancio_conti c join public.bilanci_4sezioni b on b.documento_id = c.documento_id
  cross join lateral (select case when b.esercizio <= 2019 then 'precedente' else 'attuale' end as impianto) i
 where b.quadra
 order by i.impianto, c.sezione, c.codice, c.lato, b.periodo_al desc, b.data_stampa desc nulls last;
