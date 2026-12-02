set local lock_timeout = '4s';

-- I codici alfanumerici espliciti L.CN10G26 e L.B0219Y125 e i riferimenti
-- L.FAT.1945 escono dalla chiave prodotto. Il riferimento FAT non diventa un lotto.
lock table public.articoli_fornitore, public.lotti_decisioni_import in share row exclusive mode;

CREATE OR REPLACE FUNCTION public.nome_senza_lotto(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select btrim(regexp_replace(
    regexp_replace(
      regexp_replace(
        regexp_replace(regexp_replace(coalesce(p, ''), '\s+L\.\s?((?:[A-Z]{1,3}[0-9]{2,}[A-Z][0-9]{2,}|FAT\.[0-9]{3,}))\M(?:\s+.*)?$', '', 'i'), '\s*//.*$', ''),
        '\s+LOTTO\M.*$', '', 'i'),
      '\s+L\.?\s?(?:L\.?\s?)?(\d{3,}(?!\d)(?!\s?(?:mm|cm)\M)\S*|\d{1,3}[-/+]\S*|\d+[A-WYZ]\S*|FATT\S*)(\s.*)?$', '', 'i'),
    '[\s\-–:,;]+$', ''))
$function$;

CREATE OR REPLACE FUNCTION public.lotti_chiave(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select nullif(btrim(regexp_replace(
           regexp_replace(
             regexp_replace(
               regexp_replace(
                 regexp_replace(regexp_replace(upper(coalesce(p, '')), '\s+L\.\s?((?:[A-Z]{1,3}[0-9]{2,}[A-Z][0-9]{2,}|FAT\.[0-9]{3,}))\M(?:\s+.*)?$', ''), '\s+', ' ', 'g'),
               '\s*//.*$', ''),
             '\s+LOTTO\M.*$', ''),
           '\s+L\.\s?(\S*[-/]\S*|\S*\.\S*\.\S*)(\s.*)?$', ''),
         '\s+L\.?\s?(?:L\.?\s?)?(\d{3,}(?!\d)(?!\s?(?:MM|CM)\M)\S*|\d{1,3}[-/+]\S*|\d+[A-WYZ]\S*|FATT\S*)(\s.*)?$', '')), '')
$function$;

CREATE OR REPLACE FUNCTION public.lotto_da_descrizione(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select nullif(btrim(coalesce(
    substring(p from '(?i)\s+L\.\s?([A-Z]{1,3}[0-9]{2,}[A-Z][0-9]{2,})\M(?:\s+.*)?$'),
    substring(p from '(?i)\mLOTTO\M[\s:.]*(.*)$'),
    substring(p from '(?i)\s+L\.?\s?(?:L\.?\s?)?((?:\d{3,}(?!\d)(?!\s?(?:mm|cm)\M)|\d{1,3}[-/+]|\d+[A-WYZ]|FATT)\S*(?:\s.*)?)$'))), '')
$function$;

CREATE OR REPLACE FUNCTION public.lotti_codice_fornitore(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select nullif(coalesce(
    substring(upper(coalesce(p, '')) from '\s+L\.\s?([A-Z]{1,3}[0-9]{2,}[A-Z][0-9]{2,})\M(?:\s+.*)?$'),
    substring(upper(coalesce(p, '')) from 'LOTTO\s*(?:N[°.]?R?\.?)?\s*([A-Z0-9][A-Z0-9./-]*)'),
    substring(upper(coalesce(p, '')) from '\sL\.\s?(\S*[-/]\S*|\S*\.\S*\.\S*)')), '')
$function$;

-- Le righe di fattura originali restano immutate. Consolida solo articoli senza
-- conversioni documentate e con la stessa associazione, preservando la decisione.
do $unisci$
declare
  origine public.articoli_fornitore%rowtype;
  arrivo public.articoli_fornitore%rowtype;
  regola_origine public.lotti_decisioni_import%rowtype;
  regola_arrivo public.lotti_decisioni_import%rowtype;
  chiave_pulita text;
  id_arrivo uuid;
begin
  for origine in
    select a.* from public.articoli_fornitore a
    where a.chiave ~* '\s+L\.\s?((?:[A-Z]{1,3}[0-9]{2,}[A-Z][0-9]{2,}|FAT\.[0-9]{3,}))\M(?:\s+.*)?$'
      and not exists (select 1 from public.articoli_fornitore_unione u where u.id=a.id)
    order by a.soggetto_id,a.chiave
  loop
    chiave_pulita:=public.lotti_chiave(origine.chiave);
    select * into arrivo from public.articoli_fornitore
      where soggetto_id=origine.soggetto_id and chiave=chiave_pulita;
    select * into regola_origine from public.lotti_decisioni_import
      where soggetto_id=origine.soggetto_id and chiave=origine.chiave;
    select * into regola_arrivo from public.lotti_decisioni_import
      where soggetto_id=origine.soggetto_id and chiave=chiave_pulita;

    if chiave_pulita is null or origine.stato<>'associato' or origine.nome_nostro_id is null
      or origine.stato_conversione='documentata'
      or jsonb_array_length(origine.codici_articolo) > 0
      or num_nonnulls(origine.massa_per_unita_g, origine.pezzi_per_unita, origine.volume_per_unita_ml) > 0
      or (arrivo.id is not null and (arrivo.stato<>'associato' or arrivo.nome_nostro_id is distinct from origine.nome_nostro_id))
      or (regola_origine.chiave is not null and (not regola_origine.attiva or regola_origine.nome_nostro_id is distinct from origine.nome_nostro_id))
      or (regola_arrivo.chiave is not null and (not regola_arrivo.attiva or regola_arrivo.nome_nostro_id is distinct from origine.nome_nostro_id))
    then
      raise exception 'Il codice in coda a «%» non può essere unito a «%»: verifica decisioni e conversioni.',
        origine.chiave,chiave_pulita;
    end if;

    id_arrivo:=coalesce(arrivo.id,origine.id);
    insert into public.articoli_fornitore_unione(id,canonico_id,chiave_prima,chiave_dopo,descrizione_prima)
    values (origine.id,id_arrivo,origine.chiave,chiave_pulita,origine.descrizione);

    if origine.id=id_arrivo then
      update public.articoli_fornitore
      set chiave=chiave_pulita,descrizione=public.nome_senza_lotto(origine.descrizione)
      where id=origine.id;
    else
      update public.articoli_fornitore
      set righe=righe+origine.righe,
          prima_data=least(prima_data,origine.prima_data),
          ultima_data=greatest(ultima_data,origine.ultima_data),
          unita_misura=case when origine.ultima_data>=ultima_data then origine.unita_misura else unita_misura end
      where id=id_arrivo;

      update public.articoli_fornitore
      set stato='escluso',nome_nostro_id=null,deciso_il=now(),
          deciso_da='Descrizione unita allo stesso articolo senza il riferimento di lotto'
      where id=origine.id;
    end if;

    insert into public.lotti_decisioni_import(soggetto_id,chiave,descrizione_xml,nome_nostro_id,fonte,registrata_il,attiva)
    values (origine.soggetto_id,chiave_pulita,public.nome_senza_lotto(origine.descrizione),origine.nome_nostro_id,
            coalesce(regola_origine.fonte,origine.deciso_da,'Dizionario ImpresaSemplice'),
            coalesce(regola_origine.registrata_il,origine.deciso_il,now()),true)
    on conflict (soggetto_id,chiave) do nothing;

    update public.lotti_decisioni_import
    set attiva=false,
        descrizione_xml=coalesce(regola_origine.descrizione_xml,origine.descrizione),
        nome_nostro_id=origine.nome_nostro_id,
        fonte=coalesce(regola_origine.fonte,origine.deciso_da,'Dizionario ImpresaSemplice'),
        registrata_il=coalesce(regola_origine.registrata_il,origine.deciso_il,registrata_il)
    where soggetto_id=origine.soggetto_id and chiave=origine.chiave;
  end loop;
end
$unisci$;
