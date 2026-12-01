-- Valori nutrizionali Ceraldi: 182 righe del prospetto del 01/12/2026.
-- La scheda conserva le dichiarazioni originali, comprese unità, soglie e stime.
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota)
values ('valori_nutrizionali', 'soggetto_id', 'soggetti', 'id', 'chiave esterna',
        'Fornitore della referenza nel prospetto nutrizionale Ceraldi')
on conflict do nothing;

alter table public.valori_nutrizionali
    add column soggetto_id uuid references public.soggetti(id),
    add column chiave_articolo text,
    add column dati_referenza jsonb;

comment on column public.valori_nutrizionali.chiave_articolo is
    'Chiave XML da abbinare con soggetto_id ad articoli_fornitore. Può non essere ancora presente nel dizionario.';
comment on column public.valori_nutrizionali.dati_referenza is
    'Riga originale del prospetto Ceraldi con stato della verifica, base, valori grezzi, fonti ed eventuali stime. NULL per i profili generici.';

insert into public.fonti_dati
    (chiave, gruppo, dato, arriva_da, si_legge_da, lavori, tabelle, viste, associazione)
values ('lotti_nutrizione_ceraldi', 'Lotti', 'Valori nutrizionali delle referenze di acquisto',
        'Ceraldi_Valori_Nutrizionali_Prodotti.xlsx del 01/12/2026, schede ed etichette citate nelle singole righe.',
        'valori_nutrizionali.dati_referenza', array['Lotti', 'Ricette'],
        'valori_nutrizionali, articoli_fornitore, nomi_nostri',
        'ricette_ingredienti_nutrizione, ricette_nutrizione',
        'Fornitore e chiave XML calcolata con lotti_chiave. Il canonico viene letto dal dizionario corrente.')
on conflict (chiave) do update
set dato = excluded.dato, arriva_da = excluded.arriva_da, si_legge_da = excluded.si_legge_da,
    lavori = excluded.lavori, tabelle = excluded.tabelle, viste = excluded.viste,
    associazione = excluded.associazione, aggiornato_il = now();

create index valori_nutrizionali_referenza_idx
    on public.valori_nutrizionali (soggetto_id, chiave_articolo)
    where dati_referenza is not null;
