-- L'arancino ha già una ricetta di produzione, con la variante collegata alla base.
-- Registra l'esito sulla ricetta esistente senza cambiare il collegamento Menu.
update public.ricette r
set web_dati = jsonb_set(coalesce(r.web_dati, '{}'::jsonb), '{riscontro_allergeni_20261202}',
    jsonb_build_object(
        'stato','Allergeni individuati · verifica delle altre componenti aperta',
        'nota','La ricetta Lotti eredita la base arancino con pangrattato, provola, burro e Grana Padano. Verificare i solfiti della referenza e il lisozima da uovo del Grana effettivo.',
        'fonti',jsonb_build_array('Ricettario Ceraldi · Arancini di riso · base e variante funghi e provola','https://www.ceraldicaffe.it/menu/'),
        'matrice',
           (select jsonb_object_agg(codice,
               case when codice in ('glutine','latte') then 'Presente'
                    when codice in ('uova','solfiti') then 'Da verificare'
                    else 'Non documentato' end)
            from unnest(array['glutine','crostacei','uova','pesce','arachidi','soia','latte',
                         'frutta_guscio','sedano','senape','sesamo','solfiti','lupini','molluschi']) a(codice)))),
    aggiornata_il = now()
from public.ricette b
where r.nome = 'arancini di riso funghi e provola (variante di: arancini di riso)'
  and r.base_id = b.id and b.nome = 'arancini di riso (base)'
  and not coalesce(r.web_dati,'{}'::jsonb) ? 'riscontro_allergeni_20261202'
  and exists (select 1 from public.prodotti p where p.codice = 'PRD-000555' and p.nome = 'Arancini di riso funghi e provola');
