-- Le quantità provengono dalle aggiunte alla dose nel Ricettario Ceraldi.
-- Le farciture del babà conservano la resa per pezzo registrata nel gestionale.
with da_correggere as (
  select r.* from public.ricette r
  where r.id in (
    '40863638-d5c0-59c9-958a-2a0745872708', -- Arancini, 300 g di funghi per 24 pezzi
    '64681317-d676-5b97-a912-f97087e36f41', -- Frolla al cioccolato, 120 g di cacao per dose
    '4fbb3475-0aa5-58f8-9546-40e4bc6dffb8' -- Frolla alle mandorle, 400 g di mandorle per dose
  ) and r.extra_per='pezzo' and r.web_dati #>> '{ricettario_unico,modalita}'='adds'
), copie as (
  insert into public.ricettario_backup(ricetta_id,motivo,dati)
  select r.id,'Aggiunte per dose, verifica del Ricettario Ceraldi',to_jsonb(r) from da_correggere r
  returning ricetta_id
)
update public.ricette r set extra_per='dose', aggiornata_il=now()
from copie c where c.ricetta_id=r.id;
