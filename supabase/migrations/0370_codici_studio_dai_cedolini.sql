-- 0370: significato dei codici dello studio paghe, scritto in fondo ai cedolini (19/11/2026).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- La legenda «CODICE GIUSTIFICATIVI» è stampata in ogni cedolino dello studio (formato Zucchetti 2023): non serve chiederla al titolare.
-- Codici trovati e voce del Foglio presenze che gli corrisponde (AH non ha una voce: è il periodo fuori dal rapporto, prima dell'assunzione o dopo le dimissioni).
alter table public.presenze_codici add column if not exists descrizione text;
insert into public.presenze_codici (codice, voce, certo, descrizione, nota) values
  ('AI', 'assenza ingiustificata', true, 'Ass.za ingiustif.', 'scritto in fondo ai cedolini dello studio'),
  ('FE', 'ferie', true, 'Ferie', 'scritto in fondo ai cedolini dello studio'),
  ('RL', 'ROL', true, 'Rid. orario lav.', 'scritto in fondo ai cedolini dello studio'),
  ('AH', null, true, 'Ass.za ass./dim. (fuori dal rapporto: prima dell''assunzione o dopo le dimissioni)', 'scritto in fondo ai cedolini dello studio'),
  ('MA', 'malattia', true, 'Malattia', 'scritto in fondo ai cedolini dello studio'),
  ('PN', 'permesso non retribuito', true, 'Perm. non retrib.', 'scritto in fondo ai cedolini dello studio'),
  ('MO', 'malattia', true, 'Malattia osped.', 'scritto in fondo ai cedolini dello studio'),
  ('PL', 'permesso', true, 'Perm.lutto/inferm.', 'scritto in fondo ai cedolini dello studio')
on conflict (codice) do update set voce = excluded.voce, certo = excluded.certo, descrizione = excluded.descrizione, nota = excluded.nota
  where public.presenze_codici.nota is null or public.presenze_codici.nota not like 'detto dal titolare%';
-- Il promemoria 66 non serve più: la risposta era nei documenti.
update public.promemoria_titolare set stato = 'chiuso' where id = 66 and argomento like 'Codici delle stampe di presenza dello studio paghe%' and stato = 'aperto';
