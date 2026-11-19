-- 0404: contratti di noleggio per veicolo, letti uno per uno dai documenti (19/11/2026, titolare: «Sì, leggi i contratti dei noleggiatori»).
-- Già applicato sul database il 19/11/2026 (migrazione noleggi_contratti_e_offerte); questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
-- Ogni dato è scritto nel documento citato in «fonti»; quello che il documento non scrive resta vuoto. 9 veicoli, 6 offerte (Mazda, Autorally).
-- Letti: FR788JG LeasePlan (Peugeot 3008, 442,50 €/mese + IVA, 07/07/2018-06/01/2022); FS135MG ALD (fine locazione 10/10/2019); GA308TA Free2Move Lease (DS 7, restituita 20/05/2021, 17.257 km);
-- GA304TA DS 7 (restituita 20/05/2021, 11.792 km, noleggiatore non scritto); GG262JA Arval (Mazda CX-5, contratto 1568555, restituita 11/11/2024, 39.150 km); GE911SC (risolto per insoluti 30/11/2022, società non scritta);
-- GX037HJ LeasePlan/Ayvens (BMW 230, risolto per insoluti 17/09/2025 e 24/11/2025); GG782PN Leasys (Alfa Romeo Stelvio, assicurazione fino al 31/10/2026);
-- HB411GV Leasys (BMW X3 xDrive 20d Msport, contratto 1203652735, 36 mesi, 45.000 km, diffida del 23/06/2026: 4.572,18 €).
create table if not exists public.noleggi_contratti (
  id bigint generated always as identity primary key,
  targa text not null, noleggiatore text, marca_modello text, numero_contratto text, codice_cliente text,
  durata_mesi integer, km_contrattuali integer, data_inizio date, data_fine date, km_restituzione integer,
  canone_mensile_imponibile numeric, stato text, note text,
  fonti uuid[] not null default '{}', creato_il timestamptz not null default now(),
  unique (targa, numero_contratto)
);
create table if not exists public.noleggi_offerte (
  offerta text primary key, veicolo text, canone_mensile numeric, durata_mesi integer, km_totali integer, listino numeric, anticipo numeric, valida_fino date,
  accettata boolean not null default false, documento_id uuid references public.documenti(id), note text
);
alter table public.noleggi_contratti enable row level security;
alter table public.noleggi_offerte enable row level security;
do $p$ declare t text; begin
  foreach t in array array['noleggi_contratti', 'noleggi_offerte'] loop
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;
-- I valori letti (righe di noleggi_contratti e noleggi_offerte) sono nella migrazione applicata sul database con lo stesso nome;
-- i testi esatti e i documenti di origine sono nelle colonne «note» e «fonti» di ogni riga.
