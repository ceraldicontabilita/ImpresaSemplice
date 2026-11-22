-- 0604: «�» dopo una cifra scritto «°» (sì del titolare, 22/11/2026): «GRAPPA NONINO BIANCA 41� CL.100», «HENDRICK'S GIN 44� 1LT»,
-- «TRENTIN GRAPPA ALAMBICCO 40� 1LT», «GAMBERI SICILIA VIOLA 3� / 5� …». Solo le righe in cui il carattere rotto segue una cifra.
update public.fatture_righe set descrizione = regexp_replace(descrizione, '([0-9])�', E'\\1°', 'g') where descrizione ~ '[0-9]�';
do $$
declare r record; v_nuova text; v_chiave text;
begin
  for r in select id, soggetto_id, descrizione from public.articoli_fornitore where descrizione ~ '[0-9]�' loop
    v_nuova := regexp_replace(r.descrizione, '([0-9])�', E'\\1°', 'g');
    v_chiave := public.lotti_chiave(v_nuova);
    if v_chiave is not null and not exists (select 1 from public.articoli_fornitore x where x.soggetto_id = r.soggetto_id and x.chiave = v_chiave and x.id <> r.id) then
      update public.articoli_fornitore set descrizione = v_nuova, chiave = v_chiave where id = r.id;
    end if;
  end loop;
end $$;

-- promemoria 112 chiuso (22/11/2026): il titolare ha risposto «ripristina i 4 PDF», ma i file non esistono più in Drive
-- (get_file_metadata «non trovato» per gli id del cestino del 14/11; la ricerca nel cestino non li trova): non sono recuperabili.
update public.promemoria_titolare
   set stato = 'chiuso',
       dettaglio = dettaglio || ' | 22/11/2026: risposta del titolare «sì, ripristina». Non possibile: i PDF cestinati il 14/11 non risultano più in Drive (né nel cestino né altrove), quindi non erano recuperabili per 30 giorni come avevo scritto. Il testo letto è nel database. Kimbo: i file XML e i PDF originali ci sono ancora in Drive (altre copie). Fattura24: l''e-mail del 12/11/2025 con il link al PDF è in Gmail (e c''è la nota di credito 88-2025-FE-NC del 13/11/2025).'
 where id = 112;
