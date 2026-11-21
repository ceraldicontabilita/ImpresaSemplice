-- 0575: «Inserisci» più sicuro (audit area 1, 21/11/2026, docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md). Verificato sui dati: nessuna registrazione manuale in prima_nota oggi.
-- Tre protezioni nel database, senza cambiare le regole di prima:
--  1) i corrispettivi non si inseriscono a mano (arrivano dagli XML del registratore, tabella corrispettivi: a mano si contano due volte);
--  2) i versamenti in banca non si inseriscono a mano su cassa e banca (la Prima nota cassa li legge dall'estratto, vista prima_nota_cassa_libro: a mano si contano due volte);
--  3) una registrazione uguale (registro, data, importo, categoria e descrizione) non si inserisce due volte.
-- In più: l'ultima registrazione fatta a mano si può annullare (non si cancella: annullato_il e motivo).
create or replace function public.prima_nota_inserisci(p_registro text, p_data date, p_verso text, p_importo numeric, p_metodo text, p_categoria text, p_descrizione text)
returns bigint language plpgsql security definer set search_path to 'public' as $$
declare
  v_id bigint;
  v_importo numeric;
  v_doppio bigint;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_registro is null or p_registro not in ('cassa','banca','sumup','carta') then
    raise exception 'Registro non valido';
  end if;
  if p_verso is null or p_verso not in ('entrata','uscita') then
    raise exception 'Scegli entrata o uscita';
  end if;
  if p_data is null or p_data < date '2026-01-01' or p_data > current_date then
    raise exception 'La data deve essere dal 01/01/2026 a oggi';
  end if;
  if p_importo is null or p_importo <= 0 or p_importo > 1000000 then
    raise exception 'Importo non valido';
  end if;
  if p_metodo is not null and p_metodo not in ('assegno','bonifico','carta','contanti','sdd') then
    raise exception 'Metodo non valido';
  end if;
  if coalesce(trim(p_categoria), '') = '' then
    raise exception 'Categoria obbligatoria';
  end if;
  if coalesce(trim(p_descrizione), '') = '' then
    raise exception 'Descrizione obbligatoria';
  end if;
  if (coalesce(p_categoria, '') || ' ' || coalesce(p_descrizione, '')) ilike '%corrispettiv%' then
    raise exception 'I corrispettivi non si inseriscono a mano: arrivano dai file XML del registratore telematico (si caricano in Importa o da Drive). A mano si contano due volte.';
  end if;
  if p_registro in ('cassa', 'banca') and (coalesce(p_categoria, '') || ' ' || coalesce(p_descrizione, '')) ilike '%versament%' then
    raise exception 'Il versamento in banca non si inserisce a mano: la Prima nota cassa lo legge dall''estratto della banca. A mano si conta due volte.';
  end if;
  v_importo := case when p_verso = 'uscita' then -round(p_importo, 2) else round(p_importo, 2) end;
  select id into v_doppio from public.prima_nota
   where registro = p_registro and data = p_data and importo = v_importo and annullato_il is null
     and lower(trim(coalesce(categoria, ''))) = lower(trim(p_categoria)) and lower(trim(coalesce(nota, ''))) = lower(trim(p_descrizione)) limit 1;
  if v_doppio is not null then
    raise exception 'Esiste già una registrazione uguale (numero %): stesso registro, data, importo, categoria e descrizione. Se è un fatto diverso, cambia la descrizione.', v_doppio;
  end if;
  insert into public.prima_nota (registro, data, importo, metodo, esito, nota, fonte, categoria)
  values (p_registro, p_data, v_importo, p_metodo, 'dichiarato', trim(p_descrizione), 'inserimento manuale del titolare', trim(p_categoria))
  returning id into v_id;
  return v_id;
end $$;

-- Annulla una registrazione fatta a mano da «Inserisci» (solo quelle: le altre righe della Prima nota non si toccano da qui).
create or replace function public.prima_nota_annulla_manuale(p_id bigint, p_motivo text default null) returns text
language plpgsql security definer set search_path to 'public' as $$
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  update public.prima_nota set annullato_il = now(), annullato_motivo = coalesce(nullif(trim(p_motivo), ''), 'annullata dal titolare (inserimento a mano)')
   where id = p_id and fonte = 'inserimento manuale del titolare' and annullato_il is null;
  if not found then return 'non_annullabile'; end if;
  return 'annullata';
end $$;
grant execute on function public.prima_nota_annulla_manuale(bigint, text) to authenticated;
