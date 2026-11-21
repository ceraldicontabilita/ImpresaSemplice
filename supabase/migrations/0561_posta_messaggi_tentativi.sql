-- 0561: posta_messaggi.tentativi: un messaggio si segna completo (uid) solo a fine lavoro; se la funzione si ferma, al giro dopo si riprova, al massimo 3 volte.
alter table public.posta_messaggi add column if not exists tentativi int not null default 0;
