-- 0630: l'acqua del rubinetto è illimitata (titolare, 22/11/2026: «l'applicazione non può bloccarsi sull'acqua giacenza insufficiente: l'acqua è del rubinetto, c'è sempre»).
-- La regola «acqua e ghiaccio non contano» valeva solo per gli ingredienti SENZA nome nostro; gli arancini hanno «acqua» con il nome nostro «Acqua», quindi finivano nel controllo
-- della giacenza («Giacenza insufficiente: segnalato, scarico a mano»). Ora è un dato del nome nostro: nomi_nostri.illimitato. Un ingrediente con un nome nostro illimitato
-- risulta «saltato» (non conta: nessun controllo e nessuno scarico dal magazzino), come l'acqua senza nome nostro.
alter table public.nomi_nostri add column if not exists illimitato boolean not null default false;

update public.nomi_nostri set illimitato = true where id = '34716530-3f55-498e-b450-528e39c8641f' and nome = 'Acqua' and not illimitato;

do $do$
declare d text;
begin
  d := pg_get_functiondef('public.produzione_righe'::regproc);
  d := replace(d, 'if i.nome_nostro_id is null and i.testo ~*', 'if (i.nome_nostro_id is not null and exists (select 1 from public.nomi_nostri nn where nn.id = i.nome_nostro_id and nn.illimitato)) or i.nome_nostro_id is null and i.testo ~*');
  execute d;
end $do$;
