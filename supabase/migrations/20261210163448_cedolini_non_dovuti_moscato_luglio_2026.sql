-- Dichiarazione del titolare del 10/12/2026: Moscato Emanuele, cessato il 01/07/2026, non ha il cedolino di luglio;
-- la liquidazione finale è nel cedolino di agosto 2026.
insert into public.cedolini_non_dovuti (dipendente_id, anno, mese, motivo)
select d.id, 2026, 7, 'cessato il 01/07/2026: nessun cedolino di luglio; la liquidazione finale è nel cedolino di agosto 2026 (dichiarazione del titolare del 10/12/2026)'
  from public.dipendenti d where d.codice_fiscale = 'MSCMNL88R26F839C'
on conflict (dipendente_id, anno, mese) do nothing;
