-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114121124): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists atti_riscossione (
  codice_atto text primary key,
  anno_imposta int,
  primo_versamento date,
  ultimo_versamento date,
  n_f24 int,
  imposta_9001 numeric,
  sanzioni_interessi_9002 numeric,
  da_associare boolean not null,
  evidenza text,
  documenti_evidenza uuid[] not null default '{}',
  da_confermare boolean not null default true,
  creato_il timestamptz default now()
);
insert into atti_riscossione(codice_atto, anno_imposta, primo_versamento, ultimo_versamento, n_f24, imposta_9001, sanzioni_interessi_9002, da_associare, evidenza, documenti_evidenza)
select a.codice_atto, min(a.anni_riferimento[1]), min(a.data_versamento), max(a.data_versamento), count(*), sum(a.imposta_9001), sum(a.sanzioni_9002), bool_or(a.da_associare),
  case a.codice_atto
   when '47871671013' then 'Il codice atto è scritto nel ruolo 2013/250026 della cartella 07120130079039185: comunicazione 36-bis su UNICO 2010 (periodo 2009), predisposta il 15/12/2011, consegnata il 10/01/2012, reso esecutivo il 04/12/2012. I versamenti 2012-2013 sono rate prima dell''iscrizione a ruolo.'
   when '08139101326' then 'Conto «Avviso bonario IVA 2012» con questo codice atto nelle schede contabili del commercialista (saldo 7.686,80 al 2018/2019).'
   when '02679141628' then 'Conto «Avviso bonario IVA 2015» con questo codice atto nelle schede contabili del commercialista (saldo 20.144,97 al 2018, 1.528,85 al 2019).'
   when '07346511426' then 'Anno 2013: probabile conto «Avviso bonario IVA 2013» (6.543,99 nelle schede), il codice atto non è scritto nel conto: da confermare.'
  end,
  case a.codice_atto
   when '47871671013' then array['135f090a-46aa-4864-95a9-383a1f79bef3']::uuid[]
   when '08139101326' then array['464fcf87-6d37-413a-b510-42416b54c9b5','5e7be4c7-9905-4b14-99cd-1de5cff1fe7c']::uuid[]
   when '02679141628' then array['464fcf87-6d37-413a-b510-42416b54c9b5','5e7be4c7-9905-4b14-99cd-1de5cff1fe7c']::uuid[]
   when '07346511426' then array['5e7be4c7-9905-4b14-99cd-1de5cff1fe7c']::uuid[]
   else '{}'::uuid[]
  end
from f24_codice_atto a group by a.codice_atto
on conflict (codice_atto) do nothing;
update f24_codice_atto set nota='prima del 2015: solo memorizzato come tributo pagato' where data_versamento < '2015-01-01' and nota is null;