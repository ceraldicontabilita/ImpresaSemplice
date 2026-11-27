-- Configurazione confermata dal titolare il 26/11/2026. Le letture e le firme operative sono indipendenti.
-- Conserva preimmagine, autore tecnico e versione come per una modifica dall'applicazione.
with precedenti as materialized (
  select p.*
  from public.haccp_punti p
  where p.attivo and p.registro = 'temperature' and p.versione = 1
    and p.soglia_min is null and p.soglia_max is null
    and left(p.nome, 2) in ('01','02','03','04','05','06','07','08','10','12')
    and p.soglia_fonte like 'FRIGO CERALDI NEW, scheda aziendale del 05/07/2023,%Massimo da confermare.'
  order by p.id for update
), storia as (
  insert into public.haccp_punti_storia (punto_id, versione, dati, autore)
  select p.id, p.versione, to_jsonb(p), current_user || ' (migrazione soglie frigo 26/11/2026)'
  from precedenti p
  returning punto_id, versione
)
update public.haccp_punti p set
  soglia_min = 3, soglia_max = 5,
  soglia_fonte = 'Intervallo confermato dal titolare il 26/11/2026 per i punti 01–08, 10 e 12.',
  versione = p.versione + 1, aggiornato_il = now()
from storia s where p.id = s.punto_id and p.versione = s.versione;
