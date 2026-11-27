-- Bevande al banco richieste dal titolare: nessuna modifica alle esclusioni di produzione.
create or replace function public.lotti_web_righe_pezzi() returns table(
 riga_id bigint, prodotto text, nome text, descrizione text, fornitore text,
 data_fattura date, numero text, unita text, fattore numeric, acquistati numeric,
 disponibili numeric, fisico_id bigint, fisico_fattore numeric, fisico_unita text, stock_key text
) language sql stable security invoker set search_path='' as $$
 with base as (
 select fr.id,coalesce(nn.nome,public.lotti_web_nome_bevanda(fr.descrizione)) nome,
 fr.descrizione,s.denominazione,f.data,f.numero,fr.unita_misura,fr.quantita,
 public.lotti_web_fattore_pezzi(fr.descrizione,fr.unita_misura) fattore,
 l.id fisico_id,(l.web_dati->>'nativeFactor')::numeric nf,l.unita fu,l.web_chiave,l.quantita fq
 from public.fatture_righe fr join public.fatture f on f.id=fr.fattura_id join public.soggetti s on s.id=f.soggetto_id
 left join public.articoli_fornitore af on af.soggetto_id=s.id and af.chiave=public.lotti_chiave(fr.descrizione)
 left join public.nomi_nostri nn on nn.id=af.nome_nostro_id
 left join public.fornitori_anagrafica fa on fa.soggetto_id=s.id
 left join public.lotti l on l.riga_id=fr.id and l.web_chiave is not null
 where f.verso='ricevuta' and not coalesce(f.nota_credito,false) and coalesce(f.tipo_documento,'') not in ('TD04','TD08')
 and fr.quantita>0 and f.data<=(now() at time zone 'Europe/Rome')::date
 and (public.lotti_web_nome_bevanda(fr.descrizione) is not null or (not coalesce(fa.escluso_magazzino,false) and coalesce(af.stato,'')<>'escluso'))
 ), saldo as (
 select b.*,b.quantita*b.fattore-coalesce((select sum((case when m.tipo='storno' then -1 else 1 end)*
 case when m.lotti_pezzi is not null then m.lotti_pezzi*b.fattore/nullif(m.lotti_fattore,0) else m.quantita*b.fattore end)
 from public.magazzino_movimenti m where m.riga_id=b.id),0) residuo from base b where b.nome is not null
 )
 select id,lower(trim(nome)),nome,descrizione,denominazione,data,numero,unita_misura,fattore,quantita*fattore,
 case when fattore is null then null when fisico_id is not null then greatest(0,least(residuo,fq/nullif(nf,0)*fattore)) else greatest(0,residuo) end,
 fisico_id,nf,fu,web_chiave from saldo
$$;
