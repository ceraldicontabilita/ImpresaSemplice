-- Storico prezzi d'acquisto (titolare, 09/12/2026).
-- Lotti e magazzino restano solo 2026 (carica_fattura_xml scarta le fatture anteriori: "fuori_periodo").
-- Per l'andamento prezzi e il comparatore serve però la lettura storica di tutte le fatture ricevute.
-- Questo registro conserva SOLO le righe di prezzo delle fatture XML ricevute già archiviate in Storage
-- (bucket archivio-originali) e non registrate in `fatture`: non crea fatture, soggetti, lotti, giacenze,
-- pagamenti o scritture. La lettura usa gli stessi helper del caricatore canonico (xp, num,
-- descrizione_decodificata, ripara_mojibake, fattura_righe_numerate, testo_da_bytes, lotti_chiave).

-- Albero delle relazioni: tabelle e colonne di legame dichiarate prima della creazione.
insert into public.albero_tabelle (tabella, ramo, ruolo, nota, scritta_il) values
  ('prezzi_acquisto_storico', 'Fatture', 'dati', 'Righe di prezzo delle fatture XML ricevute anteriori al 2026, lette dagli originali in Storage: solo statistiche e confronto prezzi, mai lotti, magazzino o contabilità', now()),
  ('prezzi_storico_letture', 'Fatture', 'dati', 'Esito della lettura storica dei prezzi per ogni originale XML di fattura (coda idempotente)', now())
on conflict do nothing;

insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota, scritta_il) values
  ('prezzi_acquisto_storico', 'documento_id', 'documenti', 'id', 'chiave esterna', 'originale XML da cui viene la riga', now()),
  ('prezzi_acquisto_storico', 'soggetto_id', 'soggetti', 'id', 'chiave esterna', 'fornitore già in anagrafica per partita IVA; la lettura storica non crea soggetti', now()),
  ('prezzi_storico_letture', 'documento_id', 'documenti', 'id', 'chiave esterna', 'originale XML letto', now())
on conflict do nothing;

create table if not exists public.prezzi_acquisto_storico (
  id bigint generated always as identity primary key,
  documento_id uuid not null references public.documenti(id) on delete cascade,
  corpo integer not null,
  linea integer not null,
  soggetto_id uuid references public.soggetti(id) on delete set null,
  paese_fornitore text,
  piva_fornitore text,
  cf_fornitore text,
  fornitore text not null,
  tipo_documento text,
  numero text,
  data date not null,
  descrizione text not null,
  chiave text,
  codici_articolo jsonb not null default '[]'::jsonb,
  quantita numeric,
  unita_misura text,
  prezzo_unitario numeric,
  prezzo_totale numeric,
  aliquota_iva numeric,
  natura text,
  letto_il timestamptz not null default now(),
  unique (documento_id, corpo, linea)
);
create index if not exists prezzi_acquisto_storico_sogg_chiave on public.prezzi_acquisto_storico (soggetto_id, chiave, data);
create index if not exists prezzi_acquisto_storico_piva_chiave on public.prezzi_acquisto_storico (piva_fornitore, chiave, data);
create index if not exists prezzi_acquisto_storico_data on public.prezzi_acquisto_storico (data);

create table if not exists public.prezzi_storico_letture (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  esito text not null,
  righe integer not null default 0,
  motivo text,
  letto_il timestamptz not null default now()
);

alter table public.prezzi_acquisto_storico enable row level security;
alter table public.prezzi_storico_letture enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename='prezzi_acquisto_storico' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.prezzi_acquisto_storico for select to authenticated using ((select public.ammesso() as ammesso));
  end if;
  if not exists (select 1 from pg_policies where tablename='prezzi_storico_letture' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.prezzi_storico_letture for select to authenticated using ((select public.ammesso() as ammesso));
  end if;
  -- Elenco fatture ricevute dal portale AdE (tabella creata il 09/12/2026): stessa lettura degli altri registri.
  if to_regclass('public.cassetto_fatture_ricevute') is not null
     and not exists (select 1 from pg_policies where tablename='cassetto_fatture_ricevute' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.cassetto_fatture_ricevute for select to authenticated using ((select public.ammesso() as ammesso));
  end if;
end $$;

-- Coda: originali XML di fattura verificati in Storage, senza fattura registrata e non ancora letti per lo storico.
create or replace function public.storico_prezzi_coda(p_limite integer default 40)
returns table (documento_id uuid, percorso text)
language sql stable security definer set search_path = public as $$
  select d.id, s.percorso
  from public.documenti d
  join public.documenti_originali_storage s on s.documento_id = d.id and s.stato = 'verificato'
  where d.tipo = 'fattura_xml'
    and s.percorso like '%.xml'
    and not exists (select 1 from public.fatture f where f.documento_id = d.id)
    and not exists (select 1 from public.prezzi_storico_letture l where l.documento_id = d.id)
  order by d.id
  limit greatest(1, least(coalesce(p_limite, 40), 200));
$$;

-- Lettura di un originale: verifica l'impronta, legge intestazione e righe, registra l'esito. Idempotente.
create or replace function public.storico_prezzi_leggi_xml(p_documento uuid, p_base64 text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_bytes bytea := decode(p_base64, 'base64');
  v_sha text := encode(sha256(v_bytes), 'hex');
  v_atteso text; v_soc text; v_txt text; v_doc xml;
  h record; b record;
  v_paese text; v_piva text; v_cf text; v_den text; v_sogg uuid;
  v_righe integer := 0; v_n integer;
  v_esito text; v_motivo text;
begin
  select sha256 into v_atteso from public.documenti where id = p_documento and tipo = 'fattura_xml';
  if v_atteso is null then
    return jsonb_build_object('esito', 'non_censito');
  end if;
  if v_atteso <> v_sha then
    insert into public.prezzi_storico_letture(documento_id, esito, motivo)
    values (p_documento, 'impronta_diversa', 'Il file letto da Storage non coincide con l''impronta registrata')
    on conflict (documento_id) do update set esito = excluded.esito, motivo = excluded.motivo, righe = 0, letto_il = now();
    return jsonb_build_object('esito', 'impronta_diversa');
  end if;

  select valore into strict v_soc from public.impostazioni where chiave = 'partita_iva_societa';

  begin
    v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
    if left(v_txt, 1) <> '<' then raise exception 'SCARTO:non è un XML leggibile'; end if;
    v_doc := xmlparse(document v_txt);
    if (xpath('local-name(/*)', v_doc))[1]::text <> 'FatturaElettronica' then
      raise exception 'SCARTO:non è una FatturaElettronica';
    end if;

    select * into h from xmltable(('/' || public.xp('FatturaElettronica/FatturaElettronicaHeader')) passing v_doc columns
      ced_paese text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdPaese')),
      ced_piva  text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdCodice')),
      ced_cf    text path (public.xp('CedentePrestatore/DatiAnagrafici/CodiceFiscale')),
      ced_den   text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Denominazione')),
      ced_nome  text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Nome')),
      ced_cogn  text path (public.xp('CedentePrestatore/DatiAnagrafici/Anagrafica/Cognome')),
      ces_piva  text path (public.xp('CessionarioCommittente/DatiAnagrafici/IdFiscaleIVA/IdCodice')),
      ces_cf    text path (public.xp('CessionarioCommittente/DatiAnagrafici/CodiceFiscale')));

    if btrim(coalesce(h.ced_piva, '')) = v_soc or btrim(coalesce(h.ced_cf, '')) = v_soc then
      raise exception 'SCARTO:fattura emessa dalla società';
    end if;
    if not (btrim(coalesce(h.ces_piva, '')) = v_soc or btrim(coalesce(h.ces_cf, '')) = v_soc) then
      raise exception 'SCARTO:fattura non intestata alla società';
    end if;

    v_paese := upper(coalesce(nullif(btrim(h.ced_paese), ''), 'IT'));
    v_piva := nullif(btrim(h.ced_piva), ''); v_cf := nullif(btrim(h.ced_cf), '');
    v_den := btrim(coalesce(h.ced_den, nullif(btrim(concat_ws(' ', h.ced_nome, h.ced_cogn)), ''), ''));
    if v_den = '' then raise exception 'SCARTO:fornitore senza denominazione'; end if;

    -- Solo ricerca in anagrafica: la lettura storica non crea soggetti.
    if v_piva is not null then
      select id into v_sogg from public.soggetti where paese = v_paese and partita_iva = v_piva;
    elsif v_cf is not null then
      select id into v_sogg from public.soggetti where partita_iva is null and codice_fiscale = v_cf;
    end if;

    for b in
      select * from xmltable(('/' || public.xp('FatturaElettronica/FatturaElettronicaBody')) passing v_doc columns
        ord for ordinality,
        corpo xml path '.',
        tipo text path (public.xp('DatiGenerali/DatiGeneraliDocumento/TipoDocumento')),
        numero text path (public.xp('DatiGenerali/DatiGeneraliDocumento/Numero')),
        data text path (public.xp('DatiGenerali/DatiGeneraliDocumento/Data')))
    loop
      if nullif(btrim(b.data), '') is null then continue; end if;
      insert into public.prezzi_acquisto_storico(documento_id, corpo, linea, soggetto_id, paese_fornitore, piva_fornitore,
        cf_fornitore, fornitore, tipo_documento, numero, data, descrizione, chiave, codici_articolo, quantita, unita_misura,
        prezzo_unitario, prezzo_totale, aliquota_iva, natura)
      select p_documento, b.ord, r.numero_linea, v_sogg, v_paese, v_piva, v_cf, v_den, btrim(b.tipo), btrim(b.numero),
             left(btrim(b.data), 10)::date,
             d.descr, public.lotti_chiave(d.descr),
             coalesce((select jsonb_agg(jsonb_build_object('tipo', btrim(c.tipo), 'valore', btrim(c.valore)) order by c.o)
                       from xmltable(('/*/' || public.xp('CodiceArticolo')) passing r.linea columns
                         o for ordinality, tipo text path (public.xp('CodiceTipo')), valore text path (public.xp('CodiceValore'))) c
                      where nullif(btrim(c.valore), '') is not null), '[]'::jsonb),
             public.num(x.q), nullif(btrim(x.um), ''), public.num(x.pu), public.num(x.pt), public.num(x.al), x.nat
      from public.fattura_righe_numerate(b.corpo) r
      cross join lateral xmltable('/*' passing r.linea columns
        des text path (public.xp('Descrizione')),
        q text path (public.xp('Quantita')), um text path (public.xp('UnitaMisura')),
        pu text path (public.xp('PrezzoUnitario')), pt text path (public.xp('PrezzoTotale')),
        al text path (public.xp('AliquotaIVA')), nat text path (public.xp('Natura'))) x
      cross join lateral (select public.ripara_mojibake(public.descrizione_decodificata(x.des)) as descr) d
      where nullif(btrim(d.descr), '') is not null
      on conflict (documento_id, corpo, linea) do nothing;
      get diagnostics v_n = row_count;
      v_righe := v_righe + v_n;
    end loop;
    v_esito := 'letto'; v_motivo := null;
  exception when others then
    v_esito := case when sqlerrm like 'SCARTO:%' then 'scartato' else 'errore' end;
    v_motivo := left(regexp_replace(sqlerrm, '^SCARTO:', ''), 300);
    v_righe := 0;
  end;

  insert into public.prezzi_storico_letture(documento_id, esito, righe, motivo)
  values (p_documento, v_esito, v_righe, v_motivo)
  on conflict (documento_id) do update set esito = excluded.esito, righe = excluded.righe, motivo = excluded.motivo, letto_il = now();
  return jsonb_build_object('esito', v_esito, 'righe', v_righe, 'motivo', v_motivo);
end;
$$;

revoke all on function public.storico_prezzi_coda(integer) from public, anon, authenticated;
revoke all on function public.storico_prezzi_leggi_xml(uuid, text) from public, anon, authenticated;

-- Tutte le righe di prezzo d'acquisto: 2026 dalle fatture registrate (fonte canonica) e anni precedenti dal registro storico.
-- I due insiemi sono disgiunti: il registro storico legge solo originali senza fattura registrata.
-- Costo netto = prezzo_totale / quantita (regola «Confronto prezzi»). Il nome nostro viene dal dizionario (articoli_fornitore).
create or replace view public.prezzi_acquisto_righe with (security_invoker = true) as
with r as (
  select 'fattura'::text as fonte, f.documento_id, f.soggetto_id, s.partita_iva as piva_fornitore,
         coalesce(s.denominazione, f.denominazione_fornitore_xml) as fornitore,
         f.numero, f.data, coalesce(f.nota_credito, false) as nota_credito,
         fr.descrizione, public.lotti_chiave(fr.descrizione) as chiave, fr.codici_articolo,
         fr.quantita, fr.unita_misura, fr.prezzo_unitario, fr.prezzo_totale, fr.aliquota_iva
  from public.fatture_righe fr
  join public.fatture f on f.id = fr.fattura_id and f.verso = 'ricevuta'
  left join public.soggetti s on s.id = f.soggetto_id
  union all
  select 'storico', p.documento_id, p.soggetto_id, p.piva_fornitore, p.fornitore,
         p.numero, p.data, p.tipo_documento in ('TD04', 'TD08'),
         p.descrizione, p.chiave, p.codici_articolo,
         p.quantita, p.unita_misura, p.prezzo_unitario, p.prezzo_totale, p.aliquota_iva
  from public.prezzi_acquisto_storico p
)
select r.*,
       case when coalesce(r.quantita, 0) > 0 and r.prezzo_totale is not null
            then round(r.prezzo_totale / r.quantita, 6) end as costo_netto,
       af.nome_nostro_id, nn.nome as nome_nostro, af.stato as stato_associazione
from r
left join public.articoli_fornitore af on af.soggetto_id = r.soggetto_id and af.chiave = r.chiave
left join public.nomi_nostri nn on nn.id = af.nome_nostro_id;

comment on view public.prezzi_acquisto_righe is
  'Righe di prezzo d''acquisto: fatture registrate (2026) + registro storico. Solo statistiche e confronti: non è magazzino né contabilità.';
