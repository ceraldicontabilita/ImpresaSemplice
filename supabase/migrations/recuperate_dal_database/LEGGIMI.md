# Migrazioni recuperate dal database

Queste 25 migrazioni sono già applicate al database (tabella `supabase_migrations.schema_migrations`), ma al momento dell'esecuzione non erano state salvate nel repository. Il 22/11/2026 sono state copiate dal database, senza modificarle: ogni file è una copia fedele (stessa lunghezza e stesso md5 delle istruzioni salvate nel database), con in più la prima riga di commento.

Stanno in una sottocartella perché **sono già applicate: non vanno rieseguite dalla CLI** (`supabase db push` o simili). Sono qui solo come documentazione e per poter ricostruire il database da zero. Alcune hanno errori o dipendono dallo stato di quel giorno (per esempio leggono la definizione di una vista o funzione e la riscrivono): non vanno corrette né riapplicate.

Elenco (versione, nome):

1. 20261114061400 cedolini_tipo
2. 20261114064517 drive_da_spostare_nuovi_percorsi
3. 20261114064650 drive_da_spostare_area_06
4. 20261114064907 drive_da_spostare_area_07
5. 20261114073405 drive_da_spostare_area_08
6. 20261114074224 drive_da_spostare_area_90
7. 20261114074339 drive_da_spostare_aree_95_99
8. 20261114084127 drive_da_spostare_copie_cortesia
9. 20261114084712 riconoscimento_quarto_giro
10. 20261114090630 percorsi_nuovi_in_funzioni_riordino
11. 20261114092236 mappa_documenti_dove_stanno
12. 20261114093539 promemoria_titolare
13. 20261114095619 riconoscimento_quinto_giro
14. 20261114105927 riconoscimento_sesto_giro
15. 20261114110514 riconoscimento_sesto_giro_correzione_tirocini
16. 20261114110939 catalogo_tributi_e_attese_documentali
17. 20261114111306 f24_formato_barcode_candidati
18. 20261114112353 lipe_periodi_letti_dal_testo
19. 20261114120921 f24_codice_atto_9001_9002
20. 20261114121124 atti_riscossione_da_codice_atto
21. 20261114121807 f24_copie_e_viste_uniche
22. 20261114123916 iva_credito_catena
23. 20261114123939 f24_ricevute_link
24. 20261114124635 iva_liquidazioni_versamenti_2017_2020
25. 20261121072339 registro_protocollo_base
