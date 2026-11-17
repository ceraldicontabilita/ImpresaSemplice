-- 0252: tolti dai valori nutrizionali (0251) i sinonimi troppo larghi presi dal vecchio pacchetto: collegavano ingredienti diversi
-- (pan di spagna e savoiardi al pane raffermo, concentrato di pomodoro alla passata, salsiccia al salame, peperoncino al pepe,
-- provola e scamorza al fiordilatte, succhi di limone e arancia alle bucce, liquori al rum ecc.). Meglio nessun valore che uno sbagliato.
update public.valori_nutrizionali set alias = array(select a from unnest(alias) a where a <> all (case nome
    when 'Pane Raffermo' then array['pan di spagna','savoiardi']
    when 'Pomodoro' then array['concentrato di pomodoro']
    when 'Sale' then array['sodio']
    when 'Salame' then array['salsiccia','soppressata']
    when 'Pepe' then array['peperoncino']
    when 'Fiordilatte' then array['provola','scamorza','formaggio filante']
    when 'Buccia di Limone' then array['limone','succo di limone']
    when 'Buccia di Arancia' then array['arancia','succo di arancia']
    when 'Lievito in Polvere' then array['cremor tartaro']
    when 'Carne Macinata' then array['ragù']
    when 'Patate' then array['purè']
    when 'Rum' then array['alcol','amaretto','limoncello','liquore']
    else array[]::text[] end))
 where nome in ('Pane Raffermo','Pomodoro','Sale','Salame','Pepe','Fiordilatte','Buccia di Limone','Buccia di Arancia','Lievito in Polvere','Carne Macinata','Patate','Rum');
