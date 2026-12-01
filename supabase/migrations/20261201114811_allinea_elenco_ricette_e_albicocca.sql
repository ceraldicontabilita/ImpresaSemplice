-- Il catalogo combacia con le 149 schede del file completo.
-- Applica al ricettario online il reparto scelto nella copia di modifica.
with scheda as (
  select r.* from public.ricette r
  where r.nome = 'cervellatine (base)' and not r.nascosta
    and r.web_dati #>> '{ricettario_unico,nome}' = 'Cervellatine'
    and r.web_dati #>> '{ricettario_unico,reparto}' is distinct from 'rosticceria'
), backup as (
  insert into public.ricettario_backup (ricetta_id, motivo, dati)
  select r.id, 'Import dell’elenco aggiornato del 01/12/2026',
         jsonb_build_object('ricetta', to_jsonb(r),
           'ingredienti', coalesce((select jsonb_agg(to_jsonb(i) order by i.ordine, i.id)
                                    from public.ricette_ingredienti i where i.ricetta_id = r.id), '[]'::jsonb),
           'basi', coalesce((select jsonb_agg(to_jsonb(b)) from public.ricette_basi b
                             where b.ricetta_id = r.id), '[]'::jsonb))
  from scheda r
)
update public.ricette r
set web_dati = jsonb_set(r.web_dati, '{ricettario_unico,reparto}', to_jsonb('rosticceria'::text)),
    aggiornata_il = now()
from scheda s where r.id = s.id;

-- Il file aggiornato raggruppa le tre referenze di albicocca nel canonico esistente.
with input(piva, descrizione, nome) as (values
  ('04352551214', 'ELENKA CONFETTURA ALBICOCCA CF 12 KG', 'Passata di albicocca'),
  ('01992440618', 'CONFETTURA ALBICOCCA EXTRA AMORD.(75% FRUTTA)KG 1,65(04047115B)', 'Passata di albicocca'),
  ('01992440618', 'CONFETTURA EXTRA ALBICOCCA FORNO SINE DA KG 2,4', 'Passata di albicocca')
), corrispondenze as (
  select a.id, a.soggetto_id, a.chiave, i.descrizione, i.nome, n.id as nome_id
  from input i
  join public.soggetti s on s.paese = 'IT' and regexp_replace(s.partita_iva, '^IT', '', 'i') = i.piva
  join public.articoli_fornitore a on a.soggetto_id = s.id and a.chiave = public.lotti_chiave(i.descrizione)
  join public.lotti_fornitori lf on lf.soggetto_id = s.id and lf.stato = 'merce'
  left join public.nomi_nostri n on lower(btrim(n.nome)) = lower(btrim(i.nome))
  where a.ultima_data >= date '2026-01-01' and (i.nome is null or n.id is not null)
), decisioni as (
  insert into public.lotti_decisioni_import
    (soggetto_id, chiave, descrizione_xml, nome_nostro_id, fonte, registrata_il, attiva)
  select soggetto_id, chiave, descrizione, nome_id, 'Elenco aggiornato del titolare del 01/12/2026', now(), true
  from corrispondenze
  on conflict (soggetto_id, chiave) do update
    set descrizione_xml = excluded.descrizione_xml, nome_nostro_id = excluded.nome_nostro_id,
        fonte = excluded.fonte, registrata_il = excluded.registrata_il, attiva = true
    where lotti_decisioni_import.nome_nostro_id is distinct from excluded.nome_nostro_id
       or not lotti_decisioni_import.attiva
)
update public.articoli_fornitore a
set nome_nostro_id = c.nome_id, stato = case when c.nome_id is null then 'escluso' else 'associato' end,
    deciso_il = now(), deciso_da = 'Elenco aggiornato del titolare del 01/12/2026'
from corrispondenze c
where a.id = c.id and (
  a.nome_nostro_id is distinct from c.nome_id
  or a.stato is distinct from case when c.nome_id is null then 'escluso' else 'associato' end
);
