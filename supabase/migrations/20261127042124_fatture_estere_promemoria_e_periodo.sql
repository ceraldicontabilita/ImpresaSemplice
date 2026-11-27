create function public.fattura_estera_promemoria(f public.fatture_estere) returns text
language sql stable set search_path='' as $$
  select concat('Fattura estera ',f.fornitore,case when f.numero is not null then ' n. '||f.numero end,
    '. Totale ',coalesce(replace(to_char(f.totale,'FM999999999999990.00'),'.',','),'da verificare'),
    ' ',coalesce(f.valuta,'(valuta da verificare)'),'. ',
    case when f.data_ricezione is null then 'Ricezione da documentare.'
         else concat('Ricezione ',to_char(f.data_ricezione,'DD/MM/YYYY'),case when f.fonte_ricezione is not null then ' ('||f.fonte_ricezione||')' end,'.') end,
    ' Trattamento e scadenza da confermare con lo studio.')
$$;
create function public.fattura_estera_data_promemoria(f public.fatture_estere) returns date
language sql stable set search_path='' as $$
  select case when f.data_ricezione >= f.data then f.scadenza_integrazione end
$$;
revoke all on function public.fattura_estera_promemoria(public.fatture_estere), public.fattura_estera_data_promemoria(public.fatture_estere) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.avvisi_fatture_estere()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  insert into public.avvisi (tipo, per, documento_id, testo, scadenza)
  select 'fattura_estera_integrazione', 'commercialista', f.documento_id,
         public.fattura_estera_promemoria(f), public.fattura_estera_data_promemoria(f)
  from public.fatture_estere f where not f.storica
  on conflict (tipo, documento_id) do update set testo=excluded.testo, scadenza=excluded.scadenza
    where public.avvisi.stato='aperto'
      and (public.avvisi.testo, public.avvisi.scadenza) is distinct from (excluded.testo, excluded.scadenza);
  get diagnostics n = row_count;

  insert into public.avvisi (tipo, per, documento_id, testo)
  select 'fattura_estera_pagamento', 'titolare', f.documento_id,
         'Fattura estera di ' || f.fornitore || coalesce(' n. ' || f.numero, '') || ': ' || f.pagamento || '.'
  from public.fatture_estere f
  where not f.storica and f.movimento_id is null and f.paypal_id is null and num_nonnulls(f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id) = 0 and f.metodo_letto is distinct from 'trattenuta sui versamenti'
  on conflict (tipo, documento_id) do update set testo = excluded.testo where public.avvisi.stato = 'aperto';

  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  from public.fatture_estere f
  where a.tipo = 'fattura_estera_pagamento' and a.documento_id = f.documento_id and a.stato = 'aperto'
    and (num_nonnulls(f.movimento_id,f.paypal_id,f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id)>0);
  return n;
end $function$
;
create function public.aggiorna_promemoria_fattura_estera() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  update public.avvisi a
  set testo=public.fattura_estera_promemoria(new),scadenza=public.fattura_estera_data_promemoria(new)
  where a.tipo='fattura_estera_integrazione' and a.documento_id=new.documento_id and a.stato='aperto'
    and (a.testo,a.scadenza) is distinct from
        (public.fattura_estera_promemoria(new),public.fattura_estera_data_promemoria(new));
  return new;
end
$$;
revoke all on function public.aggiorna_promemoria_fattura_estera() from public, anon, authenticated;
create trigger fatture_estere_aggiorna_promemoria
after update of fornitore, numero, totale, valuta, data, data_ricezione, fonte_ricezione, scadenza_integrazione
on public.fatture_estere for each row execute function public.aggiorna_promemoria_fattura_estera();

create or replace view public.fatture_estere_elenco with (security_invoker=true) as
 SELECT f.documento_id,
    f.fornitore,
    f.paese,
    f.id_iva,
    f.numero,
    f.data,
    f.valuta,
    f.imponibile,
    f.imposta,
    f.totale,
    f.inversione_contabile,
    f.servizi,
    f.tipo_proposto,
    f.data_ricezione,
    f.fonte_ricezione,
    f.scadenza_integrazione,
    f.metodo_letto,
    f.movimento_id,
    f.pagamento,
    f.storica,
    f.anomalia,
    f.letto_il,
    f.paypal_id,
    d.nome_file,
    ( SELECT p.drive_id
           FROM documenti_posizioni p
          WHERE p.documento_id = f.documento_id
          ORDER BY p.id
         LIMIT 1) AS drive_id,
    m.data_contabile AS data_pagamento,
    - m.importo AS importo_pagato,
    pp.data AS data_paypal,
    pp.finanziamento AS finanziamento_paypal,
    ( SELECT a.testo
           FROM avvisi a
          WHERE a.documento_id = f.documento_id AND a.tipo = 'fattura_estera_integrazione'::text AND a.stato = 'aperto'::text) AS avviso_commercialista,
    ( SELECT a.testo
           FROM avvisi a
          WHERE a.documento_id = f.documento_id AND a.tipo = 'fattura_estera_pagamento'::text AND a.stato = 'aperto'::text) AS avviso_pagamento,
    f.gmail_casella,
    f.gmail_messaggio,
    f.ordine_fornitore,
    f.estratto_carta_riga,
    f.movimento_sumup_codice,
    cm.data AS data_carta,
    su.data AS data_sumup,
    sr.periodo_inizio AS periodo_commissioni_dal,
    sr.periodo_fine AS periodo_commissioni_al,
        CASE
            WHEN f.estratto_carta_id IS NOT NULL THEN 'Carta'::text
            WHEN f.movimento_sumup_codice IS NOT NULL THEN 'Carta SumUp'::text
            WHEN f.resoconto_commissioni_id IS NOT NULL THEN 'Trattenuta sui versamenti'::text
            ELSE NULL::text
        END AS canale_prova,
    ( SELECT p.drive_id
           FROM documenti_posizioni p
          WHERE p.documento_id = COALESCE(f.estratto_carta_id, f.estratto_sumup_id, f.resoconto_commissioni_id)
          ORDER BY p.id
         LIMIT 1) AS drive_prova_pagamento,
    public.data_testo(periodo.estremi[1]) as periodo_documento_dal,
    public.data_testo(periodo.estremi[2]) as periodo_documento_al,
    (select a.scadenza from public.avvisi a where a.documento_id=f.documento_id
     and a.tipo='fattura_estera_integrazione' and a.stato='aperto') as data_promemoria_studio
   FROM fatture_estere f
     JOIN documenti d ON d.id = f.documento_id
     LEFT JOIN movimenti_banca m ON m.id = f.movimento_id
     LEFT JOIN paypal_movimenti pp ON pp.transaction_id = f.paypal_id
     LEFT JOIN carte_movimenti cm ON cm.documento_id = f.estratto_carta_id AND cm.ordine = f.estratto_carta_riga
     LEFT JOIN movimenti_sumup su ON su.codice = f.movimento_sumup_codice
     LEFT JOIN sumup_versamenti_resoconti sr ON sr.documento_id = f.resoconto_commissioni_id
   left join public.documenti_testo dt on dt.documento_id=f.documento_id and f.fornitore='MongoDB Limited'
   left join lateral regexp_match(left(dt.testo, 2000),
     'billing period ([A-Za-z]+ [0-9]{1,2}, [0-9]{4})[[:space:]]*[-–][[:space:]]*([A-Za-z]+ [0-9]{1,2}, [0-9]{4})', 'i') periodo(estremi)
     on left(dt.testo,2000) !~* '(invoice date|date of issue|issued on)';
select public.avvisi_fatture_estere();
