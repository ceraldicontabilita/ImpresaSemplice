-- Bonifico del 25/07/2023 (movimento 53, 12.950 €) a Valerio: distribuzione di utili, confermato dal titolare.
-- Stesso importo di 12.950 € per Antonietta (04/08/2023), Pane Giuseppina (07/08/2023), Vincenzo e Valerio (07/08/2023, causale "per Distribuzione").
-- Nessuna riga cancellata: resta esclusa dal partitario stipendi.

update public.partitario_stipendi
set escluso = true,
    motivo_esclusione = 'distribuzione di utili (confermato dal titolare): stesso importo 12.950 € dei bonifici di distribuzione di agosto 2023'
where movimento_id = 53;
