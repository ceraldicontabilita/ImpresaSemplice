-- Il lettore dei cedolini prende anche i cedolini Zucchetti con l'intestazione «AZIENDA … PERIODO DI RIFERIMENTO /
-- CODICE FISCALE P.A.T. INAIL» (312 documenti al 12/11/2026): la parola «ZUCCHETTI» non c'è nel testo e restavano fuori.
-- Provato su 6: 1 tenuto, 5 con più dipendenti nello stesso PDF (prendono il titolo «DA DIVIDERE PER DIPENDENTE»).
create or replace function public.leggi_cedolini() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.tipo = 'da_classificare' and doc.esito_lettura = 'conservato'
             and (left(t.testo, 400) ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria'
                  or (t.testo ~ 'ZUCCHETTI' and t.testo ~ 'PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE')
                  or left(t.testo, 700) ~ 'PERIODO DI RIFERIMENTO\nCODICE FISCALE P\.A\.T\. INAIL')
             and (doc.motivo is null or doc.motivo not like 'cedolino:%')
           limit 500
  loop
    esito := public.carica_cedolino(d);
    if esito like 'cedolino %' then n := n + 1;
    elsif esito <> 'già letto' then
      -- non letto (per esempio più dipendenti nello stesso PDF): si annota e non si riprova a ogni giro;
      -- il foglio presenze non è un'anomalia: è un altro documento e va nella sua cartella
      update public.documenti set motivo = 'cedolino: ' || esito,
        categoria = case when esito like 'solo foglio presenze%' then coalesce(categoria, 'Personale - presenze') else categoria end
      where id = d;
    end if;
  end loop;
  return n;
end $$;
revoke execute on function public.leggi_cedolini() from public, anon, authenticated;
