-- Registrazione nell'albero eseguita subito prima della migrazione (08/12/2026).
insert into public.albero_relazioni (da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values ('tributi_prove','movimento_id','movimenti_banca','id','chiave esterna','addebito in banca che prova il pagamento dell''F24') on conflict do nothing;
alter table public.tributi_prove add column if not exists movimento_id bigint references public.movimenti_banca(id), add column if not exists esito_banca text;
alter table public.tributi_prove drop constraint if exists tributi_prove_ruolo_check;
alter table public.tributi_prove add constraint tributi_prove_ruolo_check check (ruolo in ('quietanza F24','delega F24 corretta (CIVIS)','comunicazione di sgravio','cartella / avviso','dichiarazione','liquidazione IVA','addebito in banca','altro'));
comment on column public.tributi_prove.esito_banca is 'pagato in banca (movimento collegato) | compensato: F24 a saldo zero | non coperto dagli estratti | addebito non trovato';
