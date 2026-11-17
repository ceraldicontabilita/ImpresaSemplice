-- 0282: altre bibite, acque, liquori, sciroppi da bar e vini riconosciuti per marca (San Benedetto, Lete, Sanbitter, Tassoni, Martini, Bacardi, Fabbri…),
-- più «cl75x6», bottiglie a perdere (VAP), succhi da 200 ml, stuzzicadenti e attrezzatura da bar. Applicato ai prodotti già in coda (richiesta del titolare, 17/11/2026).
-- Reversibile (deciso_da = «esclusione automatica»). Nessuna cancellazione.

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
    when d ~ '(\mcl\.? ?\d{2,3}(?!\d)|\d{2,3} ?cl(?![a-z]))' and d !~ '(aroma|crema|gelato|olio|aceto|latte|panna|salsa|passata|sugo|miele|essenza|colorante|succo di|polpa|puree|purè|sciroppo di)' then 'bibite e liquori'
    when d ~ '(\mfever.?tree|\mtonic\M|aperolsoda|\mcrodino|\mred bull|\mperoni\M|\mceres\M|tennent|\mkbirr|heineken|\mbeck|nastro azzurro|\mfust[oi]\M|ginger beer|\mlemonsoda|\mschweppes|\mpepsi|\mbitter\M|punt e mes|biancosarti|\mcampari|\mpernod|\mgin\M|\myoga\M|succo (yoga|ace|di frutta)|succhi (yoga|di frutta)|\macq(ua|\.)? ?(ferrarelle|vitasnella|lilia|primavera|sorgesana|san ?pellegrino|sanpellegrino|perrier|levissima|natia|lurisia|san bernardo|s\.bernardo|vera|rocchetta|boario|uliveto|sant.?anna|panna|egeria|nepi|fiuggi|elettra|electa)|\m(ferrarelle|vitasnella|levissima|sanpellegrino|perrier|lurisia)\M|\m(pinot|riesling|thurgau|gewurz\w*|taurasi\w*|vermentino|verdicchio|trebbiano|montepulciano|nero d.avola|aglianico|lacryma|lacrima|cabernet|syrah|prosecco|brut|extra dry|metodo charmat|metodo classico)\M|\m(doc|docg|igt)\M|0[.,]75 ?(l|lt)?\M|\m75 ?cl|\mrosso (igt|doc)|\mbottiglie (metodo|asprinio))'
         and d !~ '(aceto|cioccolat|cacao|gelato|torta|crema|yogurt|brioche|cornetto|croissant|panettone|salsicc|formaggio|pecorino romano|olio|prosciutto|biscott|farina|pomodor|fusilli|mortadella|minestrone)' then 'bibite e liquori'
    when d ~ '(\mfever|san ?benedetto|s\.benedetto|santagata|roccafina|\mlete\M|sanbitter|spellegrino|san ?pellegrino|tassoni|cedrata|powerade|jagerm\w*|kah?lua|passoa|tanqu?eray|martini (bianco|rosso|riserva)|pastis|jack daniel|disaronna|amaretto|unicum|bacardi|havana club|baileys|cynar|angostura|\msifone|\msoda\M|mixybar|\mron\M|punch|vecchio amaro|kinley|zueg|clicquot|\mvap\M|bellavista|\mmoio 57|manduria|pallagrello|costasera|tirabuccia|cerasuolo|cant\.? ?del taburno|valpolicella|ripass\w*|fontezoppa|rosato|\mspumante|meloncello|\mcrema (di )?melone|\mcrema .*\mcl ?\d|\mapperitivo|aperitivo|\mmixing\M|strainer|stuzzicadent|decalcific|\magenda\M|decant.?art|\mmasi cass|\msciroppo\M|nexus .*\mcl|\d{3} ?ml ?x ?\d+|\macq(ua|\.)? [a-z.]+ .*(\d ?cl|\d ?lt|\d ?l\b)|succo.*(\d{3} ?ml|ctx ?\d|x ?24)|succhi.*(ml|ctx|x ?24))'
         and d !~ '(sciroppo di (glucosio|agave|zucchero)|aceto|cioccolat|cacao|gelato|torta|yogurt|brioche|cornetto|croissant|panettone|salsicc|formaggio|olio|prosciutto|biscott|farina|fusilli|mortadella|minestrone|succo di limone|bicarbon|caustic|in sciropp|pesche|albicocche|pere a |amarene|ciliegie|gr\.? ?\d{3})' then 'bibite e liquori'
    else null
  end from t;
$function$;
update public.articoli_fornitore
   set stato = 'escluso', nome_nostro_id = null, deciso_il = now(),
       deciso_da = 'esclusione automatica 17/11/2026 (' || public.lotti_non_prodotto(descrizione) || ')'
 where stato = 'da_associare' and public.lotti_non_prodotto(descrizione) is not null;
