-- Sola lettura. La densità appartiene alla conversione confermata del prodotto, mai al nome in fattura.
do $test$
declare m uuid; densita numeric;
begin
  if (lotti_interno.fattore_lotto('GALLO ARBORIO SV KG.1','PZ','massa',null)->>'base')::numeric is distinct from 1000 then raise exception 'Peso singolo esplicito'; end if;
  if (lotti_interno.fattore_lotto('MARGARINA OLVA THERMO QUICK *SL (CT 2X5KG)','cartoni','massa',null)->>'base')::numeric is distinct from 10000 then raise exception 'Cartoni con peso scritto'; end if;
  if lotti_interno.fattore_lotto('RISO CONAD ARBORIO',null,'massa',null) is not null or
     lotti_interno.fattore_lotto('RISO 2X KG.1','PZ','massa',null) is not null or
     lotti_interno.fattore_lotto('RISO 1/2 KG','PZ','massa',null) is not null then raise exception 'Conversione non documentata'; end if;
  select nome_nostro_id,g_per_litro into m,densita from public.nomi_nostri_conversioni
      where stato='confermato' and g_per_litro>0 order by nome_nostro_id limit 1;
  if m is not null and (lotti_interno.fattore_lotto('Prodotto','KG','volume',m)->>'base')::numeric is distinct from 1000000/densita then raise exception 'Densità confermata'; end if;
end $test$;
