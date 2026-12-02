-- Fatture ricevute e formati verificati per singola referenza e unità di fattura.
-- Confezioni e cartoni restano in unità di fattura nei movimenti; i fattori
-- servono alle viste di disponibilità e allo stesso motore FIFO già in uso.
do $formati$
declare
  voce record;
  articolo public.articoli_fornitore%rowtype;
  canonico uuid;
  prova_codici jsonb;
  fonte text;
begin
  for voce in
    select * from (values
      ('04352551214','CITROLO CANNOLO MIGNON CT 3,5 KG','175455',date '2026-11-30',
        'CITR016','cartoni','Cannoli mignon','Cannoli mignon',3500::numeric,null::numeric,
        '3,5 kg per cartone; il sito non indica il numero di cialde. https://www.mepaalimentari.com/prodotto/citrolo-cannolo-mignon/'),
      ('04352551214','LAPED ZUCCHERO FONDENTE PURA CANNA CF 15 KG','175455',date '2026-11-30',
        'LAPE002','Confezioni','Zucchero fondente di canna','Zucchero fondente di canna',15000,null,
        '15 kg per confezione. https://www.mepaalimentari.com/prodotto/laped-zucchero-fondente-pura-canna/'),
      ('04352551214','PREGEL PANNACREMA TIRAMISU'' CF 1,1 KG (CT 6CF)','175455',date '2026-11-30',
        'PREG023','Confezioni','Pannacrema tiramisù','Pannacrema tiramisù',1100,null,
        '1,1 kg per barattolo fatturato; il cartone da 6 barattoli è l’unità di imballo. https://www.mepaalimentari.com/prodotto/pregel-pannacrema-tiramisu/'),
      ('04352551214','CITROLO CANNOLO ARTIGIANALE GRANDE (CT 70PZ)','151521',date '2026-10-19',
        null,'cartoni','Cannoli grandi','Cannoli grandi',null,70,
        '70 cialde per cartone. Il catalogo riporta CITR023; la riga XML non contiene un codice. https://www.mepaalimentari.com/prodotto/citrolo-cannolo-artigianale-grande/'),
      ('06356400637','CAPUTO FARINA KG.1 00 PIZZERIA','V1079624',date '2026-11-18',
        '34689','PZ','farina 0','Farina 00',1000,null,
        'Farina tipo 00, 1 kg per sacchetto. https://www.mulinocaputo.it/prodotti/pizzeria/'),
      ('06356400637','DIVELLA FARINA 00 KG.1','V1072355',date '2026-10-20',
        null,'PZ','Farina 00','Farina 00',1000,null,
        '1 kg per sacchetto, come da XML. https://www.divella.it/it/prodotti/farina-00-1kg-5kg/'),
      ('01637290634','GRANO COTTO CHIRICO KG.1,7X6','1/12755',date '2026-10-26',
        null,'PZ','Grano cotto','Grano cotto',1700,null,
        '1,7 kg per vaso fatturato a pezzo; il cartone contiene 6 vasi. https://www.itjust.eu/francais/grano-cotto-in-vetro-grano-chirico-ct-6-pz-x-1-7-kg.html'),
      ('01637290634','POMODORI PELATI KG.3 TORRENTE','1/13894',date '2026-11-24',
        '049T','CT','Pomodori pelati','Pomodori pelati',null,6,
        '6 latte per cartone. Il 3 kg nominale diverge dal peso netto e da quello sgocciolato: il peso resta da documentare sull’etichetta del lotto. https://sciattella.altervista.org/Schedeprodotti/40044.pdf#page=1')
    ) as f(piva, descrizione, numero, data_fattura, codice, unita, prima, canonico, grammi, pezzi, nota)
  loop
    select a.* into articolo
    from public.articoli_fornitore a
    join public.soggetti s on s.id=a.soggetto_id
    join public.lotti_fornitori lf on lf.soggetto_id=a.soggetto_id and lf.stato='merce'
    join public.nomi_nostri n on n.id=a.nome_nostro_id
    where s.paese='IT' and s.partita_iva=voce.piva
      and a.chiave=public.lotti_chiave(voce.descrizione)
      and a.unita_misura=voce.unita and a.stato='associato'
      and a.stato_conversione='da_verificare'
      and lower(n.nome) in (lower(voce.prima),lower(voce.canonico))
    for update of a;
    if not found then continue; end if;

    -- La descrizione e l’unità devono coincidere con l’XML identificato.
    select r.codici_articolo into prova_codici
    from public.fatture f
    join public.fatture_righe r on r.fattura_id=f.id
    where f.soggetto_id=articolo.soggetto_id and f.verso='ricevuta' and not coalesce(f.nota_credito,false)
      and f.numero=voce.numero and f.data=voce.data_fattura
      and public.lotti_chiave(r.descrizione)=articolo.chiave
      and r.unita_misura=voce.unita and r.quantita>0 and r.prezzo_totale>0
      and (voce.codice is null or r.codici_articolo @> jsonb_build_array(jsonb_build_object('valore',voce.codice)))
    order by r.id limit 1;
    if not found then continue; end if;

    select n.id into canonico from public.nomi_nostri n where lower(n.nome)=lower(voce.canonico);
    if not found then continue; end if;

    -- La correzione Farina 0 → Farina 00 non cambia movimenti già registrati.
    if articolo.nome_nostro_id<>canonico and exists (
      select 1 from public.magazzino_movimenti m
      join public.fatture_righe r on r.id=m.riga_id
      join public.fatture f on f.id=r.fattura_id
      where f.soggetto_id=articolo.soggetto_id and public.lotti_chiave(r.descrizione)=articolo.chiave
    ) then continue; end if;

    fonte := concat('XML ',voce.numero,' del ',to_char(voce.data_fattura,'DD/MM/YYYY'),
      case when voce.codice is not null then ' · codice '||voce.codice else '' end,' · ',voce.nota);
    update public.articoli_fornitore a
    set nome_nostro_id=canonico,
        deciso_il=case when a.nome_nostro_id<>canonico then now() else a.deciso_il end,
        deciso_da=case when a.nome_nostro_id<>canonico then fonte else a.deciso_da end,
        unita_conversione=voce.unita,
        massa_per_unita_g=voce.grammi,
        pezzi_per_unita=voce.pezzi,
        stato_conversione='documentata',
        fonte_conversione=fonte,
        codici_articolo=case when a.codici_articolo='[]'::jsonb then coalesce(prova_codici,'[]'::jsonb) else a.codici_articolo end
    where a.id=articolo.id;
  end loop;
end
$formati$;
