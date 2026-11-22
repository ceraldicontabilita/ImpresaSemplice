-- 0603: controllo dei dati veri che le pagine mostrano (22/11/2026).
-- Chromium con dati finti prova solo l'aspetto: errori come una descrizione in base64 o con caratteri rotti si vedono solo sui dati veri.
-- La funzione scorre le colonne di testo «da leggere» (descrizione, nome, denominazione, causale, nota, titolo, oggetto, beneficiario, controparte, motivo)
-- e conta: testo in base64, codifica sbagliata (mojibake), carattere rotto, entità html, valori tecnici (null, undefined…).
-- Si lancia prima di dire che una pagina è a posto: select * from scansione_testi_rotti();
create or replace function public.scansione_testi_rotti()
returns table (tabella text, colonna text, problema text, n bigint, esempio text)
language plpgsql security definer set search_path to 'public' as $$
declare c record; i int; v_n bigint; v_es text;
  pats text[][] := array[
    ['testo in base64', '^[A-Za-z0-9+/]{32,}={0,2}$'],
    ['codifica sbagliata', '(Ã.|Â.|â€)'],
    ['carattere rotto', '�'],
    ['entità html', '&(amp|lt|gt|quot|apos|#[0-9]+);'],
    ['valore tecnico', '^(null|undefined|NaN|\[object Object\]|None)$']];
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  for c in select col.table_name as t, col.column_name as k
             from information_schema.columns col join information_schema.tables tb on tb.table_schema = col.table_schema and tb.table_name = col.table_name
            where col.table_schema = 'public' and tb.table_type = 'BASE TABLE' and col.data_type in ('text', 'character varying')
              and col.column_name ~ '(descrizione|nome|denominazione|causale|nota|titolo|oggetto|beneficiario|controparte|motivo)'
              and col.table_name not in ('documenti_testo', 'posta_da_leggere', 'posta_messaggi', 'censimento_contenuto', 'p7m_estratti') loop
    for i in 1 .. array_length(pats, 1) loop
      begin
        execute format('select count(*), min(left(%I, 80)) from public.%I where %I ~ %L', c.k, c.t, c.k, pats[i][2]) into v_n, v_es;
        if v_n > 0 then tabella := c.t; colonna := c.k; problema := pats[i][1]; n := v_n; esempio := v_es; return next; end if;
      exception when others then null;
      end;
    end loop;
  end loop;
end $$;

-- promemoria 112: il fornitore con partita IVA 11359591002 è Fattura24 S.r.l.; la fattura è la 7742-2025-FE dell'11/11/2025, 234,24 €
update public.promemoria_titolare
   set dettaglio = replace(dettaglio, '1 del 2025 (fornitore con partita IVA 11359591002)', '1 del 2025 (Fattura24 S.r.l., fattura 7742-2025-FE dell''11/11/2025, 234,24 €, abbonamento: non c''è nel gestionale)')
 where id = 112;
