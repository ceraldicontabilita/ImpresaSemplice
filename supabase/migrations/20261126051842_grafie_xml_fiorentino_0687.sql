-- Nell'ultimo elenco due lettere accentate delle fatture sono diventate U+FFFD.
-- Stesso soggetto, stesso formato, tutti gli altri caratteri identici.
do $grafie$
declare r record; sog uuid; nome uuid; originale text; fonte_visa constant text:='Elenco AMMETTI 26/11/2026 · grafia XML fattura F.lli Fiorentino';
begin
 select id into strict sog from public.soggetti where paese='IT' and partita_iva='01637290634';
 for r in select * from (values
   ('CREMA CUCINA E PIZZA UN� ML500X20','CREMA CUCINA E PIZZA UNÌ ML500X20'),
   ('STRUTTO RAFFINATO UN�GR� KG.25','STRUTTO RAFFINATO UNÌGRÀ KG.25')
 ) x(file_xml,chiave_fattura) loop
  if translate(r.chiave_fattura,'ÌÀ','��')<>r.file_xml then raise exception 'Grafie non equivalenti'; end if;
  select nome_nostro_id into strict nome from public.lotti_decisioni_import
   where soggetto_id=sog and chiave=r.file_xml and attiva and nome_nostro_id is not null;
  select descrizione into strict originale from public.articoli_fornitore where soggetto_id=sog and chiave=r.chiave_fattura;
  insert into public.lotti_decisioni_import(soggetto_id,chiave,descrizione_xml,nome_nostro_id,fonte)
   values(sog,r.chiave_fattura,originale,nome,fonte_visa) on conflict do nothing;
  update public.articoli_fornitore a set nome_nostro_id=nome,stato='associato',deciso_da=fonte_visa,deciso_il=now()
   where a.soggetto_id=sog and a.chiave=r.chiave_fattura and (a.stato,a.nome_nostro_id) is distinct from ('associato'::text,nome)
   and a.deciso_il<=(select registrata_il from public.lotti_decisioni_import where soggetto_id=sog and chiave=r.chiave_fattura);
 end loop;
end $grafie$;
