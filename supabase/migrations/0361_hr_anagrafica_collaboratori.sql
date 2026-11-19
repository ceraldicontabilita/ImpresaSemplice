-- 0361: HR, pagina «Anagrafica» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione.
-- Regole: i dati arrivano dai documenti (cedolini, comunicazioni obbligatorie UNILAV). Ruolo, contratto, assunzione e cessazione
-- scritti a mano restano in colonne «_manuale» separate e hanno la precedenza solo se compilate; dato mancante = campo vuoto.

alter table public.dipendenti
  add column if not exists ruolo text,
  add column if not exists contratto_manuale text,
  add column if not exists contratto_fonte text,
  add column if not exists assunzione_manuale date,
  add column if not exists cessazione_manuale date;

-- Risposta del titolare (19/11/2026): Carotenuto Antonella ha il contratto a tempo indeterminato (l'ultima comunicazione letta era una proroga scaduta).
update public.dipendenti set contratto_manuale = 'tempo indeterminato', contratto_fonte = 'detto dal titolare il 19/11/2026'
 where nominativo = 'CAROTENUTO ANTONELLA' and contratto_manuale is null;

-- Vista come dipendenti_elenco: la tabella dipendenti è chiusa (c'è l'impronta del PIN), la vista mostra solo i campi sicuri a chi è ammesso.
create or replace view public.anagrafica_collaboratori as
with letto as (
  select distinct on (upper(u.nominativo)) upper(u.nominativo) as nom, u.tipologia, u.orario, u.data_fine, u.documento
    from public.unilav_letti u
   where u.documento in ('assunzione', 'proroga', 'trasformazione')
   order by upper(u.nominativo), u.data_invio desc nulls last, u.data_inizio desc nulls last
)
select d.id, d.nominativo, d.codice_fiscale, d.attivo, d.origine, d.ruolo,
       coalesce(d.contratto_manuale, l.tipologia) as contratto,
       case when d.contratto_manuale is not null then coalesce(d.contratto_fonte, 'inserito a mano')
            when l.tipologia is not null then 'comunicazione obbligatoria (' || l.documento || ')' end as contratto_fonte,
       case when d.contratto_manuale is null then l.orario end as orario,
       case when d.contratto_manuale is null and d.attivo and l.data_fine is not null and l.data_fine < current_date then l.data_fine end as contratto_scaduto_il,
       coalesce(d.assunzione_manuale, r.assunzione) as assunzione,
       case when not d.attivo then coalesce(d.cessazione_manuale, r.cessazione) end as cessazione,
       r.ultimo_cedolino,
       (d.pin_hash is not null) as pin_impostato, d.pin_impostato_il
  from public.dipendenti d
  left join public.rapporti_lavoro r on upper(r.nominativo) = upper(d.nominativo)
  left join letto l on l.nom = upper(d.nominativo)
 where public.ammesso();

-- Nuovo collaboratore (anche senza cedolino).
create or replace function public.dipendente_nuovo(p_nominativo text, p_codice_fiscale text default null, p_ruolo text default null,
                                                   p_contratto text default null, p_assunzione date default null)
returns uuid language plpgsql security definer set search_path to '' as $f$
declare v_id uuid; v_nome text := upper(btrim(regexp_replace(coalesce(p_nominativo, ''), '\s+', ' ', 'g')));
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if length(v_nome) < 3 then raise exception 'scrivi nome e cognome'; end if;
  if exists (select 1 from public.dipendenti where upper(nominativo) = v_nome) then raise exception 'esiste già una persona con questo nome'; end if;
  begin
    insert into public.dipendenti (nominativo, codice_fiscale, attivo, origine, ruolo, contratto_manuale, contratto_fonte, assunzione_manuale)
    values (v_nome, nullif(upper(btrim(p_codice_fiscale)), ''), true, 'manuale', nullif(btrim(p_ruolo), ''),
            nullif(btrim(p_contratto), ''), case when nullif(btrim(p_contratto), '') is not null then 'inserito a mano il ' || to_char(current_date, 'DD/MM/YYYY') end,
            p_assunzione)
    returning id into v_id;
  exception when unique_violation then raise exception 'questo codice fiscale è già nell''anagrafica';
  end;
  return v_id;
end $f$;

-- Modifica: campo vuoto = nessun dato a mano (resta quello letto dai documenti, se c'è).
create or replace function public.dipendente_anagrafica_salva(p_id uuid, p_ruolo text, p_contratto text, p_assunzione date, p_codice_fiscale text)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if not exists (select 1 from public.dipendenti where id = p_id) then raise exception 'persona inesistente'; end if;
  begin
    update public.dipendenti as d set
      ruolo = nullif(btrim(p_ruolo), ''),
      contratto_manuale = nullif(btrim(p_contratto), ''),
      contratto_fonte = case when nullif(btrim(p_contratto), '') is null then null
                             when contratto_manuale is not distinct from nullif(btrim(p_contratto), '') then contratto_fonte
                             else 'inserito a mano il ' || to_char(current_date, 'DD/MM/YYYY') end,
      assunzione_manuale = case when p_assunzione is not distinct from (select r.assunzione from public.rapporti_lavoro r where upper(r.nominativo) = upper(d.nominativo)) then null else p_assunzione end,
      codice_fiscale = nullif(upper(btrim(p_codice_fiscale)), '')
    where d.id = p_id;
  exception when unique_violation then raise exception 'questo codice fiscale è già nell''anagrafica';
  end;
end $f$;

-- Cessazione: la persona passa a «cessato» con la data dell'ultimo giorno di rapporto.
create or replace function public.dipendente_cessa(p_id uuid, p_data date)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_data is null then raise exception 'scrivi la data di cessazione'; end if;
  update public.dipendenti set attivo = false, cessazione_manuale = p_data where id = p_id;
end $f$;

-- Riattivazione: torna «in forza» e la data scritta a mano si toglie (restano quelle lette dai documenti).
create or replace function public.dipendente_riattiva(p_id uuid)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.dipendenti set attivo = true, cessazione_manuale = null where id = p_id;
end $f$;
