-- 0275: le righe di fattura che NON sono prodotti (spese, sconti, contributi, bollo, trasporto) e i prodotti che non sono ingredienti
-- (bibite, liquori, detersivi, attrezzature, minuteria/monouso) non devono comparire in «Associa» né nel magazzino (17/11/2026, richiesta del titolare).
-- 1) funzione lotti_non_prodotto(descrizione): restituisce la famiglia oppure null (null = prodotto normale, resta in coda).
-- 2) lotti_registra_riga: i nuovi articoli di questo tipo nascono già «escluso» (deciso_da = «esclusione automatica»).
-- Reversibile: dalla coda «Escluso» si può rimettere in coda un articolo (lotti_rimetti_in_coda). Nessuna cancellazione.

create or replace function public.lotti_non_prodotto(p_descrizione text)
returns text
language sql
immutable
set search_path to ''
as $function$
  with t as (select lower(btrim(coalesce(p_descrizione, ''))) as d)
  select case
    when d = '' then null
    when d ~ '^\W*(spese|spesa|sconto|sconti|abbuono|addebito|arrotond|contribut|rimborso|premio|nota (di )?(credit|debit)|costi di|costo (di )?(spedizione|trasporto)|trasporto|commission|bollo|bolli|diritti|canone|ecotass)' then 'spese e sconti'
    when d ~ '(contributo impianto|\msconto\M|arrotondamento fiscale|errore prezzo)' then 'spese e sconti'
    when d ~ '(detersiv|detergent|\mdeterg\M|sgrassat|igienizz|sanificant|candeggi|ammorbident|lavastovig|brillant(e|ante)|disinfett|ammoniaca|\mwettex|scotch.?brite|\mguanti\M|\mscopa\M|\mpaletta\M|straccio|deodorant|\msapone\M|\mpanno\M|\mpanni\M|spazzatura|sacchi monouso|spugn[ae]\M)'
         and d !~ '(pan di|torta|biscuit)' then 'detersivi e pulizia'
    when d ~ '(\m(padella|padelle|pentola|pentole|spatola|spatole|mestolo|frusta|setaccio|terrina|giravit\w*|affettatrice|bilancia|termometro|impastatrice|planetaria|frullatore|abbattitore|macinacaff\w*)\M|^\W*coltell[oi]\M|guarnizione|gastronorm|scatola da incasso|fascetta murale)' then 'attrezzature'
    when d ~ '(bicch|tovagli|cannucc|shopper|\mbobina\M|portatorte|sac a poche|posate|monouso|\mvassoi\M|\mvassoio\M|carta (igienica|da forno|termica|alluminio|argentata|assorbente|cucina)|rotolo termico|\malluminio\M|pellicola|nastro (adesivo|imballaggio)|scotch pvc|millechiodi|biadesivo|viti auto|vaschetta alluminio|moplefan|buste? (spazzatura|shop|gtm|portaposate)|sacchetti (frigo|carta|monouso|shop)|striscia di cartone|navette oro|etichett\w* (adesiv|rotol))' then 'minuteria e monouso'
    when d ~ '(\m(birra|birre|vino|vini|prosecco|spumante|champagne|franciacorta|liquore|liquori|whisky|whiskey|vodka|cognac|brandy|limoncello|sambuca|aperol|campari|vermouth|spritz|tequila|grappa|coca.?cola|fanta|sprite|aranciata|gassosa|chinotto|limonata|bibita|bibite|energy drink|acqua (minerale|naturale|frizzante)|sauvignon|chardonnay|merlot|aglianico|falanghina|primitivo|negroamaro|barolo|chianti|lambrusco|asprinio|estath[eè]|tonica|cuvee)\M)'
         and d !~ '(aceto|cioccolat|cacao|\mbaba\M|babà|gelato|\mpasta\M|aroma|torta|crema|yogurt|brioche|cornetto|croissant|panettone|salsicc|formaggio|marinat|sciroppo di vino)' then 'bibite e liquori'
    when d ~ '\m(amaro|amari|amara|rum|rhum|gin|porto|bitter|marsala|fiano|greco)\M' and d ~ '(\mcl\.? ?\d|\d ?cl\M|\d ?(l|lt)\M|\d ?°)' and d !~ '(cioccolat|cacao|baba|babà|gelato|yogurt|aroma|torta)' then 'bibite e liquori'
    when d ~ '(\mcl\.? ?\d{2,3}\M|\d{2,3} ?cl\M)' and d !~ '(aroma|crema|gelato|olio|aceto|latte|panna|salsa|passata|sugo|miele|essenza|colorante|succo di|polpa|puree|purè|sciroppo di)' then 'bibite e liquori'
    else null
  end from t;
$function$;

comment on function public.lotti_non_prodotto(text) is
  'Famiglia di una riga di fattura che non è un ingrediente (spese e sconti, detersivi e pulizia, attrezzature, minuteria e monouso, bibite e liquori) oppure null.';

create or replace function public.lotti_registra_riga(p_riga bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare r record; v_chiave text; v_fam text;
begin
  select fr.descrizione, fr.unita_misura, fr.prezzo_totale, f.data, f.soggetto_id, f.verso
    into r
  from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id where fr.id = p_riga;
  if not found or r.verso <> 'ricevuta' or r.soggetto_id is null or coalesce(r.prezzo_totale, 0) = 0 then return; end if;
  v_chiave := public.lotti_chiave(r.descrizione);
  if v_chiave is null then return; end if;
  v_fam := public.lotti_non_prodotto(r.descrizione);
  insert into public.lotti_fornitori(soggetto_id) values (r.soggetto_id) on conflict do nothing;
  insert into public.articoli_fornitore(soggetto_id, chiave, descrizione, unita_misura, prima_data, ultima_data, righe, stato, deciso_il, deciso_da)
  values (r.soggetto_id, v_chiave, btrim(regexp_replace(r.descrizione, '\s+', ' ', 'g')), r.unita_misura, r.data, r.data, 1,
          case when v_fam is null then 'da_associare' else 'escluso' end,
          case when v_fam is null then null else now() end,
          case when v_fam is null then null else 'esclusione automatica (' || v_fam || ')' end)
  on conflict (soggetto_id, chiave) do update set
    righe = public.articoli_fornitore.righe + 1,
    prima_data = least(public.articoli_fornitore.prima_data, excluded.prima_data),
    ultima_data = greatest(public.articoli_fornitore.ultima_data, excluded.ultima_data),
    descrizione = case when excluded.ultima_data >= public.articoli_fornitore.ultima_data then excluded.descrizione else public.articoli_fornitore.descrizione end,
    unita_misura = case when excluded.ultima_data >= public.articoli_fornitore.ultima_data then excluded.unita_misura else public.articoli_fornitore.unita_misura end;
end $function$;
