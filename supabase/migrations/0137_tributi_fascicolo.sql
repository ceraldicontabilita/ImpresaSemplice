-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Fascicolo del tributo (applicata il 13/11/2026): tabella tributi_fascicoli, funzione tributo_fonte_attesa(), vista tributi_fascicolo,
-- RPC tributo_fascicolo_salva(). Per ogni codice/periodo: F24 con quietanza sì/no, fonte originaria (dichiarazione) sì/no,
-- riga di estratto conto sì/no (stesso importo e «DATA INCASSO» uguale alla data di versamento). Il modello F24 del commercialista
-- dichiara ma NON è fonte. Esiti: «Corretto, controllato e pagato», «Manca la fonte originaria» (si sceglie: scaricare dal sito,
-- chiedere alla commercialista, caricarla), «Pagamento inferiore al dovuto», «Pagamento maggiore: controllare il ravvedimento»,
-- «In ritardo senza ravvedimento registrato». Il ravvedimento si registra (sanzione, interessi, nota) per i controlli sulle cartelle esattoriali.
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113061645) ──
-- Fascicolo di ogni tributo: per ogni codice/periodo si controlla F24 (quietanza), fonte originaria (dichiarazione) e riga di estratto conto.
-- Il modello F24 del commercialista NON è fonte originaria: dichiara, non prova. Se la fonte manca, il titolare dice come procurarla
-- (scaricarla dal sito, chiederla alla commercialista, caricarla lui). Un ravvedimento si registra per i controlli futuri sulle cartelle esattoriali.
create table public.tributi_fascicoli (
  sezione text not null,
  codice text not null,
  anno_k integer not null default 0,
  mese_k integer not null default 0,
  via text check (via in ('scaricare_dal_sito', 'chiedere_commercialista', 'in_possesso')),
  fonte_stato text not null default 'mancante' check (fonte_stato in ('mancante', 'richiesta', 'caricata')),
  documento text,
  nota text,
  ravvedimento boolean not null default false,
  sanzione numeric(12,2),
  interessi numeric(12,2),
  ravvedimento_nota text,
  aggiornato_il timestamptz not null default now(),
  aggiornato_da text,
  primary key (sezione, codice, anno_k, mese_k)
);
alter table public.tributi_fascicoli enable row level security;
create policy lettura_ammessi on public.tributi_fascicoli for select to authenticated using ((select public.ammesso()));
revoke all on public.tributi_fascicoli from anon;
revoke insert, update, delete, truncate on public.tributi_fascicoli from authenticated;
grant select on public.tributi_fascicoli to authenticated;

-- che documento è la fonte originaria di quel codice
create or replace function public.tributo_fonte_attesa(p_sezione text, p_codice text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_sezione = 'REGIONI' and p_codice ~ '^38(00|12|13)$' then 'dichiarazione IRAP'
    when p_sezione = 'REGIONI' and p_codice ~ '^38(01|02|03|04|05|06)$' then 'modello 770 / certificazione (addizionali)'
    when p_codice ~ '^(2001|2002|2003|2004|2005)$' then 'dichiarazione REDDITI SC (IRES)'
    when p_codice ~ '^60[0-9]{2}$' or p_codice in ('6099') then 'dichiarazione IVA o liquidazione periodica'
    when p_codice ~ '^(1001|1012|1013|1038|1040|1041|1045|1627)$' then 'modello 770 / certificazione'
    else 'documento da individuare con la commercialista'
  end
$$;

create or replace view public.tributi_fascicolo with (security_invoker = true) as
select v.sezione, v.codice, v.natura, v.anno, v.mese, v.stato, v.dovuto, v.pagato, v.residuo, v.compensato, v.sanzione, v.ravvedimento as ravvedimento_rilevato, v.protocolli,
       v.fonte_dovuto, public.tributo_fonte_attesa(v.sezione, v.codice) as fonte_attesa,
       (v.pagato is not null) as f24_presente,
       (coalesce(v.righi_770, 0) > 0 or coalesce(fa.fonte_stato, 'mancante') = 'caricata') as dichiarazione_presente,
       coalesce(ec.tutte, false) as estratto_presente,
       coalesce(fa.fonte_stato, 'mancante') as fonte_stato, fa.via, fa.documento, fa.nota as nota_fascicolo,
       coalesce(fa.ravvedimento, false) as ravvedimento_registrato, fa.sanzione as ravv_sanzione, fa.interessi as ravv_interessi, fa.ravvedimento_nota,
       case
         when v.natura <> 'tributo' then 'Non è un tributo: nessun controllo di fonte'
         when v.stato = 'Credito in compensazione' then 'Credito in compensazione'
         when not (coalesce(v.righi_770, 0) > 0 or coalesce(fa.fonte_stato, 'mancante') = 'caricata') then 'Manca la fonte originaria'
         when v.pagato is null then 'Manca la quietanza F24'
         when not coalesce(ec.tutte, false) then 'Manca la riga di estratto conto'
         when v.dovuto is not null and v.pagato < v.dovuto - 0.005 then 'Pagamento inferiore al dovuto'
         when v.dovuto is not null and v.pagato > v.dovuto + 0.005 and not (v.ravvedimento or coalesce(fa.ravvedimento, false)) then 'Pagamento maggiore: controllare il ravvedimento'
         when v.stato = 'Pagato in ritardo' and not (v.ravvedimento or coalesce(fa.ravvedimento, false)) then 'In ritardo senza ravvedimento registrato'
         when v.dovuto is null then 'Manca il dovuto'
         else 'Corretto, controllato e pagato'
       end as esito
from public.tributi_dovuto_versato v
left join public.tributi_fascicoli fa on fa.sezione = v.sezione and fa.codice = v.codice and fa.anno_k = coalesce(v.anno, 0) and fa.mese_k = coalesce(v.mese, 0)
left join lateral (
  select bool_and(exists (select 1 from public.movimenti_banca m where m.importo = -(f.totale_debito - f.totale_credito)
                          and m.descrizione ilike '%DATA INCASSO ' || to_char(f.data_versamento, 'DD/MM/YYYY') || '%')) as tutte
  from public.f24 f where f.protocollo = any (v.protocolli)
) ec on true;
grant select on public.tributi_fascicolo to authenticated;
revoke all on public.tributi_fascicolo from anon;

create or replace function public.tributo_fascicolo_salva(p_sezione text, p_codice text, p_anno integer, p_mese integer, p_via text, p_stato text, p_documento text, p_nota text,
  p_ravvedimento boolean, p_sanzione numeric, p_interessi numeric, p_ravv_nota text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_stato = 'caricata' and btrim(coalesce(p_documento, '')) = '' then raise exception 'scrivi quale documento hai caricato'; end if;
  if p_ravvedimento and (p_sanzione is null and p_interessi is null) then raise exception 'per registrare il ravvedimento scrivi sanzione o interessi pagati'; end if;
  insert into public.tributi_fascicoli (sezione, codice, anno_k, mese_k, via, fonte_stato, documento, nota, ravvedimento, sanzione, interessi, ravvedimento_nota, aggiornato_da)
  values (p_sezione, p_codice, coalesce(p_anno, 0), coalesce(p_mese, 0), p_via, coalesce(p_stato, 'mancante'), nullif(btrim(p_documento), ''), nullif(btrim(p_nota), ''),
          coalesce(p_ravvedimento, false), p_sanzione, p_interessi, nullif(btrim(p_ravv_nota), ''), auth.jwt()->>'email')
  on conflict (sezione, codice, anno_k, mese_k) do update set via = excluded.via, fonte_stato = excluded.fonte_stato, documento = excluded.documento, nota = excluded.nota,
    ravvedimento = excluded.ravvedimento, sanzione = excluded.sanzione, interessi = excluded.interessi, ravvedimento_nota = excluded.ravvedimento_nota,
    aggiornato_il = now(), aggiornato_da = excluded.aggiornato_da;
end $$;
revoke all on function public.tributo_fascicolo_salva(text, text, integer, integer, text, text, text, text, boolean, numeric, numeric, text) from public, anon;
grant execute on function public.tributo_fascicolo_salva(text, text, integer, integer, text, text, text, text, boolean, numeric, numeric, text) to authenticated;
