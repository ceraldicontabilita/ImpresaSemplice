-- Inserimento manuale in prima nota: la registrazione può non avere una fattura (fattura_id facoltativo).
-- Tutte le 1140 righe esistenti hanno già fattura_id: nessun dato cambia.
alter table public.prima_nota alter column fattura_id drop not null;
