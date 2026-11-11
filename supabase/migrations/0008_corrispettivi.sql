-- Passo 4 (cassa): corrispettivi giornalieri dagli XML del registratore telematico.
-- Chiave: dispositivo + numero progressivo di chiusura (stesso numero = stessa chiusura, «scartato»
-- come copia; numeri diversi nello stesso giorno = chiusure diverse, entrano tutte).
create table public.corrispettivi (
  id uuid primary key default gen_random_uuid(),
  documento_id uuid not null unique references public.documenti(id) on delete restrict,
  dispositivo text not null,
  progressivo integer not null,
  rilevato_il timestamptz not null,
  data date not null,
  trasmesso_il timestamptz,
  documenti_commerciali integer,
  venduto numeric(14,2),
  imposta numeric(14,2),
  pagato_contanti numeric(14,2),
  pagato_elettronico numeric(14,2),
  pagato_ticket numeric(14,2),
  numero_ticket integer,
  non_riscosso numeric(14,2),
  sconto_a_pagare numeric(14,2),
  resi numeric(14,2),
  annulli numeric(14,2),
  altri_totali jsonb,
  creato_il timestamptz not null default now(),
  unique (dispositivo, progressivo)
);
create index corrispettivi_data_idx on public.corrispettivi(data);

create table public.corrispettivi_iva (
  id bigint generated always as identity primary key,
  corrispettivo_id uuid not null references public.corrispettivi(id) on delete cascade,
  aliquota_iva numeric(5,2),
  natura text,
  imposta numeric(14,2),
  ammontare numeric(14,2),
  importo_parziale numeric(14,2),
  resi numeric(14,2),
  annulli numeric(14,2)
);
create index corrispettivi_iva_corr_idx on public.corrispettivi_iva(corrispettivo_id);

alter table public.corrispettivi enable row level security;
alter table public.corrispettivi_iva enable row level security;
create policy lettura_ammessi on public.corrispettivi for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.corrispettivi_iva for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.corrispettivi, public.corrispettivi_iva from anon, authenticated;

-- Legge il corrispettivo dal testo XML gia' conservato del documento. Tutto o niente.
create function public.carica_corrispettivo(p_documento uuid) returns text
language plpgsql set search_path = ''
as $fn$
declare
  v_xml xml; t record; v_id uuid; v_ven numeric; v_imp numeric; v_resi numeric; v_ann numeric; v_esito text; v_motivo text;
  v_altri jsonb;
begin
  begin
    select xmlparse(document ltrim(testo, U&'\FEFF' || E' \r\n\t')) into strict v_xml
    from public.documenti_testo where documento_id = p_documento;
    if (xpath('local-name(/*)', v_xml))[1]::text <> 'DatiCorrispettivi' then
      raise exception 'NO:non è un XML di corrispettivi';
    end if;
    select * into strict t from xmltable(('/' || public.xp('DatiCorrispettivi')) passing v_xml columns
      dispositivo text path (public.xp('Trasmissione/Dispositivo/IdDispositivo')),
      progressivo text path (public.xp('Trasmissione/Progressivo')),
      trasmesso text path (public.xp('Trasmissione/DataOraTrasmissione')),
      rilevato text path (public.xp('DataOraRilevazione')),
      ndoc text path (public.xp('DatiRT/Totali/NumeroDocCommerciali')),
      contanti text path (public.xp('DatiRT/Totali/PagatoContanti')),
      elettronico text path (public.xp('DatiRT/Totali/PagatoElettronico')),
      ticket text path (public.xp('DatiRT/Totali/Ticket/PagatoTicket')),
      nticket text path (public.xp('DatiRT/Totali/Ticket/NumeroTicket')),
      sconto text path (public.xp('DatiRT/Totali/ScontoApagare')),
      nr_servizi text path (public.xp('DatiRT/Totali/PagatoNonRiscossoServizi')),
      nr_fatture text path (public.xp('DatiRT/Totali/PagatoNonRiscossoFatture')),
      nr_ssn text path (public.xp('DatiRT/Totali/PagatoNonRiscossoDCRaSSN')),
      nr_omaggio text path (public.xp('DatiRT/Totali/PagatoNonRiscossoOmaggio')),
      nr_altro text path (public.xp('DatiRT/Totali/NonRiscosso')));
    if nullif(btrim(t.dispositivo), '') is null or nullif(btrim(t.progressivo), '') is null or nullif(btrim(t.rilevato), '') is null then
      raise exception 'NO:dispositivo, numero di chiusura o data non letti';
    end if;

    select sum(public.num(iva)), sum(coalesce(public.num(parz), public.num(amm)) + coalesce(public.num(iva), 0)),
           sum(public.num(resi)), sum(public.num(ann))
      into v_imp, v_ven, v_resi, v_ann
    from xmltable(('/*/' || public.xp('DatiRT/Riepilogo')) passing v_xml columns
      iva text path (public.xp('IVA/Imposta')), amm text path (public.xp('Ammontare')), parz text path (public.xp('ImportoParziale')),
      resi text path (public.xp('TotaleAmmontareResi')), ann text path (public.xp('TotaleAmmontareAnnulli')));
    v_altri := null;

    insert into public.corrispettivi(documento_id, dispositivo, progressivo, rilevato_il, data, trasmesso_il, documenti_commerciali,
      venduto, imposta, pagato_contanti, pagato_elettronico, pagato_ticket, numero_ticket, non_riscosso, sconto_a_pagare, resi, annulli, altri_totali)
    values (p_documento, btrim(t.dispositivo), btrim(t.progressivo)::int, t.rilevato::timestamptz,
      (t.rilevato::timestamptz at time zone 'Europe/Rome')::date, nullif(btrim(t.trasmesso), '')::timestamptz, public.num(t.ndoc)::int,
      v_ven, v_imp, public.num(t.contanti), public.num(t.elettronico), public.num(t.ticket), public.num(t.nticket)::int,
      case when coalesce(t.nr_servizi, t.nr_fatture, t.nr_ssn, t.nr_omaggio, t.nr_altro) is null then null
           else coalesce(public.num(t.nr_servizi), 0) + coalesce(public.num(t.nr_fatture), 0) + coalesce(public.num(t.nr_ssn), 0)
              + coalesce(public.num(t.nr_omaggio), 0) + coalesce(public.num(t.nr_altro), 0) end,
      public.num(t.sconto), v_resi, v_ann, v_altri)
    returning id into v_id;

    insert into public.corrispettivi_iva(corrispettivo_id, aliquota_iva, natura, imposta, ammontare, importo_parziale, resi, annulli)
    select v_id, public.num(x.al), nullif(btrim(x.nat), ''), public.num(x.iva), public.num(x.amm), public.num(x.parz), public.num(x.resi), public.num(x.ann)
    from xmltable(('/*/' || public.xp('DatiRT/Riepilogo')) passing v_xml columns
      al text path (public.xp('IVA/AliquotaIVA')), iva text path (public.xp('IVA/Imposta')), nat text path (public.xp('Natura')),
      amm text path (public.xp('Ammontare')), parz text path (public.xp('ImportoParziale')),
      resi text path (public.xp('TotaleAmmontareResi')), ann text path (public.xp('TotaleAmmontareAnnulli'))) x;
    v_esito := 'letto'; v_motivo := null;
  exception
    when unique_violation then v_esito := 'scartato'; v_motivo := 'stessa chiusura (dispositivo e numero) già presente da un altro file';
    when others then v_esito := 'conservato';
      v_motivo := case when sqlerrm like 'NO:%' then substr(sqlerrm, 4) else 'corrispettivo non letto: ' || sqlstate || ' ' || sqlerrm end;
  end;
  update public.documenti set tipo = 'corrispettivo_xml', esito_lettura = v_esito, motivo = v_motivo where id = p_documento;
  return v_esito;
end
$fn$;
revoke execute on function public.carica_corrispettivo(uuid) from public, anon, authenticated;
-- Nel lettore degli XML (0002), dopo registra_testo:
--   if v_motivo like 'XML che non è una fattura elettronica (tipo: DatiCorrispettivi)%' then
--     v_esito := public.carica_corrispettivo(v_docid);
--     select motivo into v_motivo from public.documenti where id = v_docid;
--   end if;

-- Controllo di ogni chiusura: gli annulli e i resi (IVA compresa) restano tra i pagamenti del registratore.
create view public.corrispettivi_elenco with (security_invoker = true) as
with iva as (
  select corrispettivo_id,
         round(sum(coalesce(annulli, 0) * (1 + coalesce(aliquota_iva, 0) / 100)), 2) as annulli_lordi,
         round(sum(coalesce(resi, 0) * (1 + coalesce(aliquota_iva, 0) / 100)), 2) as resi_lordi
  from public.corrispettivi_iva group by corrispettivo_id
), c as (
  select c.*, i.annulli_lordi, i.resi_lordi,
         coalesce(c.pagato_contanti, 0) + coalesce(c.pagato_elettronico, 0) + coalesce(c.pagato_ticket, 0)
           + coalesce(c.non_riscosso, 0) + coalesce(c.sconto_a_pagare, 0) as pagato,
         (select p.drive_id from public.documenti_posizioni p where p.documento_id = c.documento_id order by p.id limit 1) as drive_id
  from public.corrispettivi c left join iva i on i.corrispettivo_id = c.id
)
select id, data, progressivo, dispositivo, rilevato_il, documenti_commerciali, venduto, imposta,
       pagato_contanti, pagato_elettronico, pagato_ticket, non_riscosso, sconto_a_pagare,
       annulli_lordi, resi_lordi, pagato, venduto - pagato as differenza,
       case when venduto is null then 'non leggibile'
            when venduto = pagato then 'torna'
            when pagato - venduto = coalesce(annulli_lordi, 0) + coalesce(resi_lordi, 0) and coalesce(annulli_lordi, 0) + coalesce(resi_lordi, 0) > 0 then 'torna con annulli e resi'
            when venduto > pagato then 'venduto oltre i pagamenti'
            else 'pagamenti oltre il venduto' end as controllo,
       data < date '2026-01-01' as storico,
       drive_id
from c;

create view public.corrispettivi_mesi with (security_invoker = true) as
select to_char(data, 'YYYY-MM') as mese, count(*) as chiusure, count(distinct data) as giorni,
       sum(venduto) as venduto, sum(pagato_contanti) as contanti, sum(pagato_elettronico) as elettronico,
       sum(pagato_ticket) as ticket, sum(non_riscosso) as non_riscosso,
       count(*) filter (where controllo not in ('torna', 'torna con annulli e resi')) as da_verificare,
       bool_and(storico) as storico
from public.corrispettivi_elenco group by to_char(data, 'YYYY-MM');

grant select on public.corrispettivi_elenco, public.corrispettivi_mesi to authenticated;
revoke all on public.corrispettivi_elenco, public.corrispettivi_mesi from anon;
