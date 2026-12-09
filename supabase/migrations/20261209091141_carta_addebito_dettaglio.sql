-- Prima nota banca: dettaglio dell'addebito mensile della carta (Nexi/BNL).
-- Dato il movimento di banca, trova l'estratto carta con lo stesso addebito e restituisce gli acquisti della rata,
-- con la fattura estera collegata (e lo stato dell'autofattura) e, per le altre righe, le fatture pagate con carta
-- dello stesso importo (collegamento per importo, da confermare).
create or replace function public.carta_addebito_dettaglio(p_movimento bigint)
returns jsonb
language plpgsql
stable
security invoker
set search_path to ''
as $function$
declare
  m record; e record; v_righe jsonb; v_acq numeric; v_rimb numeric;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;

  select mb.id, mb.data_contabile, mb.importo, mb.descrizione into m from public.movimenti_banca mb where mb.id = p_movimento;
  if not found then return null; end if;
  if m.importo >= 0 or m.descrizione !~* 'carta' then return null; end if;

  select x.documento_id, x.carta, x.chiusura, x.addebito, x.bollo, x.spese, x.spese_invio, x.precedente into e
  from public.carte_estratti x
  where x.addebito = -m.importo and m.data_contabile between x.chiusura and x.chiusura + 45
  order by x.chiusura desc limit 1;
  if not found then
    return jsonb_build_object('movimento_id', m.id, 'estratto', null,
      'motivo', 'Non trovo un estratto carta con questo addebito: l''estratto non è ancora caricato.');
  end if;

  select coalesce(jsonb_agg(r.riga order by r.ordine), '[]'::jsonb),
         coalesce(sum(r.importo) filter (where r.importo > 0), 0), coalesce(-sum(r.importo) filter (where r.importo < 0), 0)
  into v_righe, v_acq, v_rimb
  from (
    select cm.ordine, cm.importo,
      jsonb_build_object(
        'ordine', cm.ordine, 'data', cm.data, 'importo', cm.importo, 'descrizione', cm.descrizione,
        'tipo', case when cm.importo > 0 then 'acquisto' else 'rimborso' end,
        'estera', (
          select jsonb_build_object(
            'documento_id', fe.documento_id, 'fornitore', fe.fornitore, 'paese', fe.paese, 'numero', fe.numero, 'data', fe.data,
            'valuta', fe.valuta, 'totale', fe.totale, 'tipo_proposto', fe.tipo_proposto,
            'stato_autofattura', c.stato_autofattura, 'scadenza_integrazione', fe.scadenza_integrazione,
            'giorni_ritardo', c.giorni_ritardo, 'autofattura_numero', c.autofattura_numero,
            'autofattura_inviata_il', c.autofattura_inviata_il, 'autofattura_non_dovuta', fe.autofattura_non_dovuta)
          from public.fatture_estere fe
          left join public.fatture_estere_autofattura_controllo c on c.documento_id = fe.documento_id
          where fe.estratto_carta_id = cm.documento_id and fe.estratto_carta_riga = cm.ordine),
        'fatture', (
          select coalesce(jsonb_agg(jsonb_build_object('fornitore', s.denominazione, 'numero', f.numero) order by f.numero), '[]'::jsonb)
          from public.prima_nota p
          join public.fatture f on f.id = p.fattura_id
          join public.soggetti s on s.id = f.soggetto_id
          where p.registro = 'carta' and p.annullato_il is null and abs(p.importo) = abs(cm.importo))
      ) as riga
    from public.carte_movimenti cm
    where cm.documento_id = e.documento_id
  ) r;

  return jsonb_build_object(
    'movimento_id', m.id, 'estratto', jsonb_build_object(
      'documento_id', e.documento_id, 'carta', e.carta, 'chiusura', e.chiusura, 'addebito', e.addebito,
      'bollo', e.bollo, 'spese', e.spese, 'spese_invio', e.spese_invio, 'precedente', e.precedente,
      'acquisti', v_acq, 'rimborsi', v_rimb),
    'righe', v_righe);
end
$function$;