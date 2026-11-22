-- 0627: clienti nell'anagrafica unica (titolare 22/11/2026: «parti dai clienti in anagrafica»).
-- L'anagrafica è `soggetti`: lì stanno già anche i clienti delle fatture emesse (fatture.verso = 'emessa'). Il ruolo (fornitore, cliente) non si scrive due volte:
-- si legge dai documenti (vista soggetti_ruoli). Le 68 fatture emesse della tabella fatture_emesse legavano il cliente per TESTO (cessionario_piva):
-- ora hanno soggetto_id con chiave esterna (scritta nell'albero). I clienti che mancavano (14, tutti con partita IVA) si creano dai dati della fattura (denominazione e partita IVA lette nell'XML);
-- la Legione Carabinieri (2 fatture, nessuna partita IVA né codice fiscale nei dati) resta senza collegamento: promemoria 115; le righe nuove trovano o creano da sole il cliente (trigger). I fornitori non cambiano: le pagine dei fornitori leggono fornitori_anagrafica.
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('fatture_emesse', 'soggetto_id', 'soggetti', 'id', 'chiave esterna')
on conflict do nothing;

alter table public.fatture_emesse add column if not exists soggetto_id uuid references public.soggetti(id);

create or replace function public.soggetto_id_cliente(p_piva text, p_nome text) returns uuid
language plpgsql security definer set search_path = public as $fn$
declare v_id uuid; v_p text := nullif(upper(trim(coalesce(p_piva, ''))), ''); v_n text := nullif(trim(coalesce(p_nome, '')), '');
begin
  if v_p is not null then
    select id into v_id from public.soggetti where paese = 'IT' and upper(trim(partita_iva)) = v_p limit 1;
    if v_id is not null then return v_id; end if;
    if v_n is null then return null; end if;
    insert into public.soggetti(paese, partita_iva, denominazione) values ('IT', v_p, v_n) returning id into v_id;
    return v_id;
  end if;
  -- senza partita IVA né codice fiscale l'anagrafica non può crearla (vincolo soggetti_check) e il dato non si inventa: resta senza collegamento
  return null;
end $fn$;

create or replace function public.fatture_emesse_soggetto() returns trigger
language plpgsql as $fn$
begin
  if new.soggetto_id is null then new.soggetto_id := public.soggetto_id_cliente(new.cessionario_piva, new.cessionario_nome); end if;
  return new;
end $fn$;

create trigger fatture_emesse_soggetto before insert or update of cessionario_piva, cessionario_nome on public.fatture_emesse
  for each row execute function public.fatture_emesse_soggetto();

update public.fatture_emesse set soggetto_id = public.soggetto_id_cliente(cessionario_piva, cessionario_nome) where soggetto_id is null;

create or replace view public.soggetti_ruoli with (security_invoker = true) as
select s.id as soggetto_id, s.denominazione, s.partita_iva, s.codice_fiscale,
       (exists (select 1 from public.fornitori_anagrafica a where a.soggetto_id = s.id)
        or exists (select 1 from public.fatture f where f.soggetto_id = s.id and f.verso = 'ricevuta')) as e_fornitore,
       (exists (select 1 from public.fatture f where f.soggetto_id = s.id and f.verso = 'emessa')
        or exists (select 1 from public.fatture_emesse e where e.soggetto_id = s.id)) as e_cliente
  from public.soggetti s;
grant select on public.soggetti_ruoli to authenticated;
