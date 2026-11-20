-- Lettura delle righe delle cartelle rifatta riga per riga (titolare, 20/11/2026)
-- Difetto della 0458: nelle cartelle vecchie ogni riga ha tre importi (a ruolo, compensi entro e oltre le scadenze)
-- e, quando la descrizione va a capo, gli importi stanno sulla riga SOPRA. La lettura sul testo tutto di fila
-- prendeva l'importo della riga sbagliata o saltava la riga.
-- Ora cartelle_righe_leggi():
--   * guarda una riga del testo alla volta; l'importo a ruolo è il primo degli importi in fondo alla riga;
--   * se la riga non ha importi li prende dalla riga sopra (solo importi, non ancora usata), altrimenti da quella sotto;
--   * rilegge sempre tutte le cartelle e corregge le righe già scritte (stessa chiave documento + numero di riga);
--   * colonna nuova «valida»: le righe di una lettura vecchia che la nuova non trova più restano ma non si usano.
-- Controllo: per tutte le 31 cartelle la somma delle righe torna con il totale scritto nella cartella.
-- Già applicato sul database (migrazione cartelle_righe_lettura_per_righe); prima lettura: 355 righe corrette o aggiunte.

alter table public.cartelle_righe add column if not exists valida boolean not null default true;
comment on column public.cartelle_righe.valida is 'Falso se la riga veniva da una lettura vecchia e la lettura nuova non la trova più: non si usa.';

create or replace function public.cartelle_righe_leggi()
returns integer
language plpgsql
security definer
set search_path to ''
as $function$
declare
  d record; v_righe text[]; i int; n int; v_l text; m text[]; v_imp text; v_usata boolean[];
  v_tot int := 0; v_cambiate int;
  c_importi constant text := '^\d[\d.]*,\d{2}( \d[\d.]*,\d{2}){0,2}$';
begin
  if (select auth.role()) in ('anon', 'authenticated') and not public.ammesso() then raise exception 'accesso non consentito'; end if;
  for d in
    select l.documento_id, l.numero_atto, t.testo
      from public.letture_riscossione l
      join public.documenti_testo t on t.documento_id = l.documento_id
     where l.sottotipo = 'cartella_pagamento' and l.numero_atto is not null
  loop
    select array_agg(btrim(regexp_replace(x, '\s+', ' ', 'g')) order by o) into v_righe
      from regexp_split_to_table(d.testo, E'\n') with ordinality as s(x, o);
    n := 0;
    v_usata := array_fill(false, array[coalesce(cardinality(v_righe), 0) + 1]);
    for i in 1 .. coalesce(cardinality(v_righe), 0) loop
      v_l := v_righe[i];
      -- riga con gli importi in fondo (uno nelle cartelle nuove, tre in quelle vecchie: a ruolo, compensi entro e oltre le scadenze)
      m := regexp_match(v_l, '^(\d{1,2}?) ((?:19|20)\d{2}) ([0-9][0-9A-Z]{3}) (.*?)((?: \d[\d.]*,\d{2}){1,3})$');
      if m is not null then
        v_imp := split_part(btrim(m[5]), ' ', 1);
      else
        -- riga senza importi: stanno sulla riga sopra (descrizione andata a capo) oppure su quella sotto
        m := regexp_match(v_l, '^(\d{1,2}?) ((?:19|20)\d{2}) ([0-9][0-9A-Z]{3}) (.+)$');
        if m is null then continue; end if;
        v_imp := null;
        if i > 1 and v_righe[i - 1] ~ c_importi and not v_usata[i - 1] then
          v_imp := split_part(v_righe[i - 1], ' ', 1); v_usata[i - 1] := true;
        elsif i < cardinality(v_righe) and v_righe[i + 1] ~ c_importi
              and not (i + 2 <= cardinality(v_righe) and v_righe[i + 2] ~ '^\d{1,2} (?:19|20)\d{2} [0-9][0-9A-Z]{3} ' and v_righe[i + 2] !~ ' \d[\d.]*,\d{2}$') then
          v_imp := split_part(v_righe[i + 1], ' ', 1); v_usata[i + 1] := true;
        end if;
        if v_imp is null then continue; end if;
      end if;
      if public.importo_it(v_imp) is null then continue; end if;
      n := n + 1;
      insert into public.cartelle_righe (documento_id, riga, numero_cartella, anno, codice, descrizione, importo, valida)
      values (d.documento_id, n, d.numero_atto, m[2]::int, m[3], btrim(m[4]), public.importo_it(v_imp), true)
      on conflict (documento_id, riga) do update
        set numero_cartella = excluded.numero_cartella, anno = excluded.anno, codice = excluded.codice,
            descrizione = excluded.descrizione, importo = excluded.importo, valida = true
      where (public.cartelle_righe.anno, public.cartelle_righe.codice, public.cartelle_righe.importo, public.cartelle_righe.valida, coalesce(public.cartelle_righe.descrizione, ''))
            is distinct from (excluded.anno, excluded.codice, excluded.importo, true, coalesce(excluded.descrizione, ''));
      get diagnostics v_cambiate = row_count;
      v_tot := v_tot + v_cambiate;
    end loop;
    update public.cartelle_righe r set valida = false where r.documento_id = d.documento_id and r.riga > n and r.valida;
    get diagnostics v_cambiate = row_count;
    v_tot := v_tot + v_cambiate;
  end loop;
  return v_tot;
end $function$;

create or replace view public.cartelle_righe_tributi with (security_invoker = true) as
with una as (
  select distinct on (r.numero_cartella) r.numero_cartella, r.documento_id
    from public.cartelle_righe r where r.valida order by r.numero_cartella, r.documento_id
)
select r.numero_cartella, r.riga, r.anno, r.codice as codice_ruolo, r.descrizione, r.importo,
       case r.codice
         when '1001' then array['1001'] when '905A' then array['1001']
         when '914A' then array['3802']
         when '9361' then array['3848', '3847']
         when '1012' then array['1012']
         when '937C' then array['1713', '1712']
         else null end as codici_f24,
       s.ente_creditore, s.importo_cartella, s.data_notifica, s.pagata, s.data_pagamento, s.importo_pagato,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = r.documento_id order by x.id limit 1) as drive_id,
       s.ha_ricevuta
  from public.cartelle_righe r
  join una u on u.numero_cartella = r.numero_cartella and u.documento_id = r.documento_id
  join public.cartelle_stato s on s.numero_cartella = r.numero_cartella
 where r.valida;

select public.cartelle_righe_leggi();
