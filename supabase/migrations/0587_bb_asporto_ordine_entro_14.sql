-- 0587: asporto B&B si ordina entro le 14:00 del giorno prima del ritiro (risposta del titolare, 21/11/2026; regola del vecchio gestionale: il bar sa nel pomeriggio cosa preparare per l'indomani).
-- Nuova impostazione `bb_asporto_ordine_entro` (default 14:00, modificabile in B&B › Impostazioni). Solo per l'albergatore (bb_alb_asporto_crea); il titolare non è vincolato.
insert into public.impostazioni (chiave, valore) values ('bb_asporto_ordine_entro', '14:00') on conflict (chiave) do nothing;

create or replace function public.bb_alb_asporto_crea(p_token text, p_giorno date, p_ora time without time zone, p_righe jsonb, p_chiave text, p_nota text default null) returns jsonb
 language plpgsql security definer set search_path to '' as $function$
declare v_s uuid := public.bb_alb_sessione(p_token); v_limite time; v_ordine time; v_oggi date := (now() at time zone 'Europe/Rome')::date; r jsonb; p public.prodotti%rowtype;
  v_q integer; v_tot numeric := 0; v_righe jsonb := '[]'::jsonb; v_disp numeric; v_id uuid; v_cod text; v_esistente text; v_n integer := 0;
begin
  if p_chiave is null or btrim(p_chiave) = '' then raise exception 'manca la chiave della richiesta'; end if;
  select codice into v_esistente from public.bb_asporto where struttura_id = v_s and chiave = p_chiave;
  if v_esistente is not null then return jsonb_build_object('esito', 'gia_creato', 'codice', v_esistente); end if;
  select valore::time into v_limite from public.impostazioni where chiave = 'bb_asporto_ritiro_entro';
  select valore::time into v_ordine from public.impostazioni where chiave = 'bb_asporto_ordine_entro';
  if p_giorno is null or p_ora is null then raise exception 'indica giorno e ora del ritiro'; end if;
  if p_ora > v_limite then raise exception 'il ritiro è possibile entro le %', to_char(v_limite, 'HH24:MI'); end if;
  if v_ordine is not null and (now() at time zone 'Europe/Rome') > ((p_giorno - 1)::timestamp + v_ordine) then
    raise exception 'l''asporto si ordina entro le % del giorno prima del ritiro', to_char(v_ordine, 'HH24:MI');
  end if;
  if ((p_giorno + p_ora) at time zone 'Europe/Rome') <= now() then raise exception 'il ritiro deve essere in un momento futuro'; end if;
  if p_righe is null or jsonb_typeof(p_righe) <> 'array' or jsonb_array_length(p_righe) = 0 then raise exception 'scegli almeno un prodotto'; end if;
  for r in select * from jsonb_array_elements(p_righe) loop
    v_n := v_n + 1; if v_n > 50 then raise exception 'troppi prodotti in un ordine'; end if;
    v_q := (r->>'quantita')::integer;
    if v_q is null or v_q <= 0 or v_q > 500 then raise exception 'quantità non valida'; end if;
    select * into p from public.prodotti where id = (r->>'prodotto_id')::bigint;
    if not found or not p.bb or p.prezzo_banco is null or p.visibilita = 'esaurito' then raise exception 'prodotto non disponibile per l''asporto'; end if;
    v_tot := v_tot + p.prezzo_banco * v_q;
    v_righe := v_righe || jsonb_build_object('prodotto_id', p.id, 'nome', p.nome, 'prezzo', p.prezzo_banco, 'quantita', v_q);
  end loop;
  perform 1 from public.bb_strutture where id = v_s for update;
  v_disp := public.bb_disponibile(v_s);
  if v_tot > v_disp then return jsonb_build_object('esito', 'credito_insufficiente', 'mancano', v_tot - v_disp, 'disponibile', v_disp, 'serve', v_tot); end if;
  v_cod := upper(substr(encode(extensions.gen_random_bytes(9), 'hex'), 1, 14));
  insert into public.bb_asporto (codice, struttura_id, giorno, ora, impegnato, chiave, nota) values (v_cod, v_s, p_giorno, p_ora, v_tot, p_chiave, nullif(btrim(p_nota), '')) returning id into v_id;
  insert into public.bb_asporto_righe (asporto_id, prodotto_id, nome, prezzo, quantita)
  select v_id, (x->>'prodotto_id')::bigint, x->>'nome', (x->>'prezzo')::numeric, (x->>'quantita')::integer from jsonb_array_elements(v_righe) x;
  return jsonb_build_object('esito', 'creato', 'codice', v_cod, 'totale', v_tot);
end $function$;

-- Domanda chiusa: QR ospite = importo del menu (il prezzo banco è già nel menu); asporto entro le 14:00 del giorno prima = sì.
update public.promemoria_titolare set stato = 'chiuso', dettaglio = dettaglio || ' Risposta del titolare (21/11/2026): sì, l''asporto si ordina entro le 14:00 del giorno prima (fatto, 0587).'
 where argomento = 'B&B: QR ospite, quanto si addebita e termine asporto' and stato <> 'chiuso';
