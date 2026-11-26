insert into public.albero_tabelle(tabella,ramo,ruolo,nota) values ('reg_fascicolo_fonti','Banca e pagamenti','dati','Collegamenti verificati tra periodo tributario e documento privato Drive') on conflict(tabella) do nothing;
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values ('reg_fascicolo_fonti','drive_id',null,null,'id esterno: non è un legame','Drive') on conflict do nothing;
create table if not exists public.reg_fascicolo_fonti (
 sezione text not null, codice text not null, anno integer not null, mese integer not null,
 drive_id text not null, tipo text not null, importo numeric, nota text not null default '',
 primary key(sezione,codice,anno,mese,drive_id)
);
alter table public.reg_fascicolo_fonti enable row level security;
