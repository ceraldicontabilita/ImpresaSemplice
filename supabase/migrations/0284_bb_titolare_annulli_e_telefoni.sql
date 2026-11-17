-- 0284 · B&B: il titolare annulla un QR o un ordine asporto non ancora usati, e vede/scollega i telefoni dell'albergatore.
-- Dal vecchio gestionale (bb_tit_annulla, bb_tit_dispositivi, bb_tit_dispositivi_scollega) e dalle regole del 07/11/2026:
--  · un QR ospite non usato si può annullare quando si vuole: il credito non è stato toccato (si scala alla lettura del banco);
--  · un ordine asporto non ancora ritirato si può annullare: l'impegno si libera (il credito libero conta solo gli ordini ancora «ordinato»);
--  · il titolare vede quanti telefoni sono collegati all'area dell'albergatore e li può scollegare tutti.
-- Nessun rimborso automatico: i rimborsi restano manuali (regola del titolare). Nessuna cancellazione di righe: si cambia lo stato.
-- Nessuna parola di cancellazione.

create or replace function public.bb_tit_voucher_annulla(p_codice text) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.bb_voucher set stato = 'annullato', annullato_il = now() where codice = upper(btrim(coalesce(p_codice, ''))) and stato = 'valido';
  if not found then return 'non_annullabile'; end if;
  return 'annullato';
end $$;

create or replace function public.bb_tit_asporto_annulla(p_codice text) returns text
language plpgsql security definer set search_path = '' as $$
declare a public.bb_asporto%rowtype;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into a from public.bb_asporto where codice = btrim(coalesce(p_codice, '')) for update;
  if not found or a.stato <> 'ordinato' then return 'non_annullabile'; end if;
  update public.bb_asporto set stato = 'annullato', annullato_il = now() where id = a.id;
  insert into public.bb_notifiche (struttura_id, testo)
  values (a.struttura_id, format('L''ordine asporto del %s è stato annullato dal bar: l''importo impegnato torna disponibile.', to_char(a.giorno, 'DD/MM/YYYY')));
  return 'annullato';
end $$;

-- Telefoni collegati: numero di sessioni aperte e ultimo uso, per ogni struttura. Nessun token esce dal database.
create or replace function public.bb_tit_telefoni() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('struttura_id', s.id, 'aperte', coalesce(x.aperte, 0), 'ultimo_uso', x.ultimo_uso) order by s.nome)
    from public.bb_strutture s
    left join (select struttura_id, count(*) filter (where chiusa_il is null and scade_il > now()) as aperte, max(ultimo_uso) as ultimo_uso
               from public.bb_sessioni group by struttura_id) x on x.struttura_id = s.id), '[]'::jsonb);
end $$;

-- Chiude tutte le sessioni aperte della struttura (l'albergatore dovrà rimettere il PIN). Non tocca PIN, credito, QR.
create or replace function public.bb_tit_telefoni_scollega(p_struttura uuid) returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.bb_sessioni set chiusa_il = now() where struttura_id = p_struttura and chiusa_il is null;
  get diagnostics n = row_count;
  return n;
end $$;
