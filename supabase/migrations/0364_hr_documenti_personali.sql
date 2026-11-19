-- 0364: HR, «Documenti personali» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione.
-- Il legame documento → persona si legge DENTRO il documento, mai dal titolo del file:
--   a) il codice fiscale della persona scritto nel testo del PDF (categorie del personale, INPS, formazione, tirocini);
--   b) il cedolino letto (cedolini.documento_id, per codice fiscale);
--   c) la certificazione unica letta (cu_percipienti, per codice fiscale);
--   d) la ricevuta del bonifico collegata a un pagamento di stipendio (pagamenti_riferimenti).
-- Un documento con più persone (Libro unico, prospetti, CU multiple) resta collegato a ognuna e porta «multipla».
-- Nei contratti, nelle dichiarazioni dei dipendenti, nelle comunicazioni obbligatorie, in formazione e TFR il codice fiscale del legale
-- rappresentante (Vincenzo Ceraldi, firma della società) non vale come legame se nello stesso documento c'è un'altra persona.
-- Niente nomi cercati nel testo: i documenti senza codice fiscale (prospetti della società, QR code presenze, curriculum di candidati) restano «senza persona».

create table if not exists public.documenti_persone (
  documento_id uuid not null references public.documenti(id),
  dipendente_id uuid not null references public.dipendenti(id),
  fonte text not null,
  multipla boolean not null default false,
  creato_il timestamptz not null default now(),
  primary key (documento_id, dipendente_id)
);
alter table public.documenti_persone enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.documenti_persone'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.documenti_persone for select using ((select public.ammesso()));
  end if;
end $p$;
create index if not exists documenti_persone_dip_idx on public.documenti_persone (dipendente_id);

-- a) codice fiscale nel testo
with cand as (
  select distinct d.id as doc, d.categoria, p.id as dip, p.codice_fiscale
    from public.documenti d
    join public.documenti_testo t on t.documento_id = d.id
    join public.dipendenti p on p.codice_fiscale is not null and position(p.codice_fiscale in upper(t.testo)) > 0
   where d.categoria like 'Personale - %' or d.categoria in ('INPS - comunicazioni', 'Tirocini', 'Formazione 4.0', 'Fondo nuove competenze')
), n as (select doc, count(*) as persone from cand group by doc)
insert into public.documenti_persone (documento_id, dipendente_id, fonte, multipla)
select c.doc, c.dip, 'codice fiscale nel testo', n.persone > 1
  from cand c join n on n.doc = c.doc
 where not (c.codice_fiscale = 'CRLVCN74L15F839W' and n.persone > 1
            and c.categoria in ('Personale - contratti', 'Personale - dichiarazioni dei dipendenti', 'Personale - comunicazioni obbligatorie', 'Personale - formazione', 'Personale - TFR'))
on conflict do nothing;

-- b) cedolini letti
insert into public.documenti_persone (documento_id, dipendente_id, fonte)
select distinct c.documento_id, p.id, 'cedolino letto'
  from public.cedolini c join public.dipendenti p on p.codice_fiscale = c.codice_fiscale
 where c.documento_id is not null
on conflict do nothing;

-- c) certificazioni uniche lette
with cu as (select distinct u.documento_id, p.id as dip from public.cu_percipienti u join public.dipendenti p on p.codice_fiscale = u.cf_percipiente where u.documento_id is not null),
     n as (select documento_id, count(*) as persone from cu group by documento_id)
insert into public.documenti_persone (documento_id, dipendente_id, fonte, multipla)
select cu.documento_id, cu.dip, 'certificazione unica letta', n.persone > 1 from cu join n using (documento_id)
on conflict do nothing;

-- d) ricevute dei bonifici di stipendio
insert into public.documenti_persone (documento_id, dipendente_id, fonte)
select distinct r.documento_id, p.id, 'ricevuta del bonifico di stipendio'
  from public.pagamenti_riferimenti r join public.dipendenti p on upper(p.nominativo) = upper(r.dipendente)
 where r.documento_id is not null
on conflict do nothing;

-- Elenco per la pagina: una riga per documento e persona, con il gruppo (tipo di documento) e il file originale su Drive.
-- (come dipendenti_elenco e anagrafica_collaboratori: la tabella dipendenti è chiusa, la vista mostra i dati solo a chi è ammesso)
create or replace view public.documenti_personali as
select dp.documento_id, dp.dipendente_id, p.nominativo, dp.fonte, dp.multipla,
       case when dp.fonte = 'cedolino letto' then 'Cedolini'
            when dp.fonte = 'ricevuta del bonifico di stipendio' then 'Bonifici'
            when dp.fonte = 'certificazione unica letta' or d.categoria = 'Personale - certificazioni uniche' then 'CU'
            when d.categoria = 'Personale - prospetti paghe' then 'Prospetti paghe e Libro unico'
            when d.categoria = 'Personale - comunicazioni obbligatorie' then 'Comunicazioni obbligatorie (Unilav)'
            when d.categoria = 'Personale - contratti' then 'Contratti'
            when d.categoria = 'Personale - dichiarazioni dei dipendenti' then 'Dimissioni e dichiarazioni'
            when d.categoria in ('Personale - formazione', 'Formazione 4.0', 'Fondo nuove competenze', 'Tirocini') then 'Formazione e attestati'
            when d.categoria = 'Personale - presenze' then 'Fogli presenze'
            when d.categoria = 'INPS - comunicazioni' then 'Comunicazioni INPS'
            when d.categoria = 'Personale - TFR' then 'TFR'
            when d.categoria = 'Personale - curriculum' then 'Curriculum'
            else 'Altri documenti' end as gruppo,
       d.categoria, d.anno_riferimento, d.nome_file, d.creato_il,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = d.id order by x.id limit 1) as drive_id
  from public.documenti_persone dp
  join public.documenti d on d.id = dp.documento_id
  join public.dipendenti p on p.id = dp.dipendente_id
 where public.ammesso();
