-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114105927): applicata ma non salvata nel repository quando fu eseguita.
insert into cartelle_drive(percorso, drive_id) values
 ('04 Tributi e contributi/TARI','1sHLesZXt-n7cNzbFhVoTZEVmocbUX14r'),
 ('05 Personale/Tirocini','1b0zLQljQqUBWRpFuQiVIlUtymxvxzvcY'),
 ('07 Società/Atti societari','1mubcD9EfSPrf5-CdO9Q4FDlGP3LmVbFq'),
 ('06 Fornitori/Bolle di consegna','1AxAJ2UMyKLs2LfaVsSkqygdW2qyjJPop'),
 ('06 Fornitori/Ordini e preventivi','1pvY94vftrz8aX-JJNe7A3jghgU1bM4-H') on conflict do nothing;
insert into mappa_documenti(tipo_documento,sezione_gestionale,cartella_percorso,per_anno,stato,note) values
 ('TARI (avvisi del Comune)','Tributi','04 Tributi e contributi/TARI',false,'attiva','solo intestati all''impresa; quelli di persone fisiche in 95 File personali'),
 ('Tirocinio (registro presenze, informativa, vidimazione)','Personale','05 Personale/Tirocini',false,'attiva','dati personali dei tirocinanti'),
 ('Atto societario (verbale di assemblea)','Società','07 Società/Atti societari',false,'attiva',null),
 ('Bolla di consegna fornitore','Fornitori','06 Fornitori/Bolle di consegna',false,'attiva',null),
 ('Ordine, offerta e preventivo','Fornitori','06 Fornitori/Ordini e preventivi',false,'attiva',null)
 on conflict (tipo_documento) do nothing;
do $mig$
declare
  d text := pg_get_functiondef('public.classifica_testo(text,text)'::regprocedure);
  marcatore text := $m$    when p_testo ~ 'Estratto conto DM$m$;
  nuove text := $r$    -- sesto giro (14/11/2026)
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'AVVISO DI PAGAMENTO TARI|Gestione (TARI|IUC)|Tari, a stralcio' then 'TARI'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'tirocinio extracurriculare|tirocinante|Da\.Dif\. Consulting' then 'Tirocini'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'VERBALE DELL.ASSEMBLEA' then 'Atti societari'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'Lieferschein' then 'Bolle di consegna'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'CONFERMA D.ORDINE|PREVENTIVO nr\.' then 'Ordini e preventivi'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'NOLEGGIO A LUNGO TERMINE' then 'Auto e noleggio'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Servizio erogato da Mooney' then 'PagoPA'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^RAI-Radiotelevisione italiana' then 'Utenze'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^genzia ntrate B\d{16}' or regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'D ?E ?L ?E ?G ?A ?I ?R ?R ?E ?V ?O ?C' then 'F24'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'Piano di Ammortamento' and regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'Finanziament' then 'Finanziamenti e mutui'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'COMUNICAZIONE DI SGRAVIO' then 'Avvisi bonari e comunicazioni AdE'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'POLIZIA MUNICIPALE UFFICIO CONTRAVVENZIONI' then 'Verbali e sanzioni'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^Fascicolo Elettronico Richiesta' then 'INPS - comunicazioni'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Conferma ricezione Il sistema ha ricevuto il file F24' then 'F24 - ricevute Entratel'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Dottore Commercialista' and regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'Spett\.le Ceraldi Group' then 'PEC e comunicazioni'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^REGISTRO CORRISPETTIVI ANNO' then 'Contabilità - registri'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ '^\*+_+CUNEO FISCALE' then 'Personale - prospetti paghe'
    when regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~* 'Scheda Tecnica' and regexp_replace(left(p_testo, 1500), '\s+', ' ', 'g') ~ 'Rev\.' then 'Lotti - schede tecniche'
$r$;
begin
  if position(marcatore in d) = 0 then raise exception 'marcatore non trovato'; end if;
  if position('sesto giro' in d) > 0 then raise exception 'già applicato'; end if;
  execute replace(d, marcatore, nuove || marcatore);
end $mig$;