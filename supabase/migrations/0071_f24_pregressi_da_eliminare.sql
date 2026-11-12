-- F24 pregressi senza ABI/CAB né quietanza (titolare, 12/11/2026): copie F24 senza data di versamento e senza ABI/CAB
-- con periodo di riferimento precedente al 2015 (IVA 2004–2006 spedite nel 2023; F24 2014). Non c'è una quietanza
-- con lo stesso codice tributo e lo stesso anno; per i codici che compaiono in altre quietanze la regola del titolare
-- consente di cestinare senza abbinare. Nulla viene cancellato: vanno in «Copie da eliminare/F24 pregressi», e il titolare le elimina.
-- Restano conservati tutti gli altri F24 senza data (periodo 2015 o successivo, o con protocollo).

update public.documenti d
set categoria = 'Da eliminare - F24 pregressi',
    motivo = 'F24 pregresso (periodo prima del 2015) senza ABI/CAB né quietanza: da eliminare (decisione del titolare)'
where d.motivo like 'F24 non letto: data del versamento non letta%'
  and d.id in (
    select p.documento_id
    from public.documenti_posizioni p join public.drive_pdf dp on dp.drive_id = p.drive_id
    where (dp.nome like '2023-01-10\_ceraldigroupsrl@gmail.com\_%' and dp.nome ~ '(2004|2005|2006)')
       or dp.nome like '%ceraldi 2014 (1).pdf'
       or dp.nome = 'CERALDI 2014 - RICEVUTO IL 01-07-2019.pdf'
       or dp.nome = 'F24 2014.pdf'
  );
