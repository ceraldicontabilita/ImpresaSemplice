-- 0340: risposte del titolare del 18/11/2026 ai promemoria 57 e 59 (ricette).
-- Numero 0340 scelto di proposito: un'altra sessione sta usando 0318-0329 (lettori dei documenti).
-- 1) acqua di rubinetto senza costo: confermato;
-- 2) quantità sbagliate: «Torta di pasta Margherita» in grammi (non kg), «Via Col Vento» 1 litro di acqua (non 1000);
-- 3) pesi medi elencati nel promemoria 57: confermati (gli altri restano «da confermare»);
-- 4) farina 00 o 0: dipende dalla ricetta, si sceglie ricetta per ricetta (resta nel promemoria 59).

update public.nomi_nostri_senza_costo s
   set nota = 'acqua di rubinetto: senza costo, confermato dal titolare il 18/11/2026'
  from public.nomi_nostri n
 where n.id = s.nome_nostro_id and lower(btrim(n.nome)) = 'acqua';

update public.ricette_ingredienti i
   set unita = 'g'
  from public.ricette r
 where r.id = i.ricetta_id and r.nome = 'Torta di pasta Margherita'
   and lower(i.unita) = 'kg' and i.quantita in (750, 300, 250);

update public.ricette_ingredienti i
   set quantita = 1
  from public.ricette r
 where r.id = i.ricetta_id and r.nome ilike 'Via Col Vento%'
   and lower(btrim(i.testo)) = 'acqua' and lower(i.unita) = 'l' and i.quantita = 1000;

update public.nomi_nostri_conversioni c
   set stato = 'confermato',
       nota = coalesce(c.nota || ' · ', '') || 'confermato dal titolare il 18/11/2026'
  from public.nomi_nostri n
 where n.id = c.nome_nostro_id and c.stato = 'da confermare'
   and n.nome in ('Uova', 'Tuorlo', 'Limoni', 'Carote', 'Cipolla', 'Peperoni', 'Lime', 'Ciliegia candita', 'Vanillina',
                  'Panna', 'Latte intero', 'Olio extravergine', 'Olio di oliva', 'Passata di pomodoro', 'Maionese', 'Margarina');

update public.promemoria_titolare
   set argomento = 'Ricette: pesi medi ancora da confermare e prezzi di fattura da sistemare',
       dettaglio = 'Il 18/11/2026 hai confermato i pesi medi di uovo, tuorlo, limone, carota, cipolla, peperone, lime, ciliegia candita, vanillina, panna, latte, olio di oliva ed extravergine, passata, maionese e margarina. '
                || 'Restano da confermare: albume 33 g, mela 180 g, ananas 700 g di polpa, pacco di pasta 500 g (pasta secca, pasta mista, bucatini), coda d''aragosta 100 g, olio di semi 0,92 kg al litro, succo di limone 3 g di limone per ml. '
                || 'Prezzi in fattura ancora da sistemare: aglio, mirtilli, gocce di cioccolato.'
 where id = 57 and stato = 'aperto';

update public.promemoria_titolare
   set argomento = 'Ricette: farina 00 o 0, ricetta per ricetta',
       dettaglio = 'Il 18/11/2026 hai confermato: acqua di rubinetto senza costo; Torta di pasta Margherita in grammi; Via Col Vento 1 litro di acqua. '
                || 'Resta la farina: hai detto che dipende dalla ricetta. Sono 23 righe con scritto solo «farina» o «farina di grano tenero»: '
                || 'savoiardi, caprese cioccolato, cornetto sfoglia (vuoto, piccolo, crema), crumble, frolla al cacao (2 righe), frolla alla vaniglia, genoise, krapfen, lingue di gatto, marzapane, '
                || 'melanzane fritta involtino, panettone di Milano, pasta sciù, paste ghiacciate al fondente, pizza parigina, prussiana mignon, strudel al cioccolato, tartelletta chiboust, vesuvio, Via Col Vento. '
                || 'Per ognuna: 00, 0 o manitoba?'
 where id = 59 and stato = 'aperto';
