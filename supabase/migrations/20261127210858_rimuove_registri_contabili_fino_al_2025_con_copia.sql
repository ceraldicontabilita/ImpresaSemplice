-- Copia i record esatti in uno schema privato prima di cambiare i registri.
lock table public.assegni_fatture, public.banca_collegamenti, public.banca_collegamenti_conferme, public.banca_verifiche_documentali, public.collegamenti, public.corrispettivi, public.corrispettivi_iva, public.fatture, public.fatture_compensate, public.fatture_contanti_app, public.fatture_emesse, public.fatture_emesse_decisioni, public.fatture_estere, public.fatture_iva, public.fatture_pdf_copie, public.fatture_righe, public.fatture_scadenze, public.noleggi_fatture_targa, public.preventivi_pagamenti, public.prima_nota, public.prima_nota_prove, public.prima_nota_storico, public.provvisori_decisioni in share row exclusive mode;

create temporary table clean_f on commit drop as select id from public.fatture where data < date '2026-01-01';
create temporary table clean_c on commit drop as select id from public.corrispettivi where data < date '2026-01-01';
create temporary table clean_pn on commit drop as select id from public.prima_nota where registro in ('cassa','banca') and data < date '2026-01-01';
create temporary table clean_b on commit drop as select id from public.banca_collegamenti where fattura_id in (select id from clean_f);
create temporary table clean_links on commit drop as
select 'fattura'::text as tipo,id::text as chiave from clean_f
union all select 'corrispettivo',id::text from clean_c
union all select 'prima_nota',id::text from clean_pn;

create temporary table clean_scope(tabella text, azione text, criterio text) on commit drop;
insert into clean_scope values
    ('fatture', 'rimuovi', $where$x.data < date '2026-01-01'$where$),
    ('fatture_emesse', 'rimuovi', $where$x.data < date '2026-01-01'$where$),
    ('fatture_estere', 'rimuovi', $where$x.data < date '2026-01-01'$where$),
    ('corrispettivi', 'rimuovi', $where$x.data < date '2026-01-01'$where$),
    ('assegni_fatture', 'rimuovi', $where$x.fattura_id in (select id from clean_f)$where$),
    ('fatture_compensate', 'rimuovi', $where$x.fattura_id in (select id from clean_f) or x.nota_credito_id in (select id from clean_f)$where$),
    ('fatture_contanti_app', 'rimuovi', $where$x.fattura_id in (select id from clean_f)$where$),
    ('fatture_emesse_decisioni', 'rimuovi', $where$x.fattura_id in (select id from clean_f) or x.corrispettivo_id in (select id from clean_c)$where$),
    ('fatture_pdf_copie', 'rimuovi', $where$x.fattura_id in (select id from clean_f)$where$),
    ('noleggi_fatture_targa', 'rimuovi', $where$x.fattura_id in (select id from clean_f)$where$),
    ('provvisori_decisioni', 'rimuovi', $where$x.fattura_id in (select id from clean_f)$where$),
    ('banca_collegamenti', 'rimuovi', $where$x.id in (select id from clean_b)$where$),
    ('banca_collegamenti_conferme', 'rimuovi', $where$x.collegamento_id in (select id from clean_b)$where$),
    ('banca_verifiche_documentali', 'rimuovi', $where$x.collegamento_id in (select id from clean_b)$where$),
    ('prima_nota_storico', 'rimuovi', $where$x.prima_nota_id in (select id from clean_pn)$where$),
    ('prima_nota_prove', 'rimuovi', $where$x.prima_nota_id in (select id from clean_pn)$where$),
    ('collegamenti', 'rimuovi', $where$exists (select 1 from clean_links l where (l.tipo=x.da_tipo and l.chiave=x.da_id) or (l.tipo=x.a_tipo and l.chiave=x.a_id))$where$),
    ('prima_nota', 'rimuovi', $where$x.id in (select id from clean_pn)$where$),
    ('fatture_righe', 'cascata', $where$x.fattura_id in (select id from clean_f)$where$),
    ('fatture_iva', 'cascata', $where$x.fattura_id in (select id from clean_f)$where$),
    ('fatture_scadenze', 'cascata', $where$x.fattura_id in (select id from clean_f)$where$),
    ('corrispettivi_iva', 'cascata', $where$x.corrispettivo_id in (select id from clean_c)$where$),
    ('prima_nota', 'scollega', $where$x.fattura_id in (select id from clean_f) and x.id not in (select id from clean_pn)$where$),
    ('preventivi_pagamenti', 'scollega', $where$x.fattura_id in (select id from clean_f)$where$),
    ('banca_verifiche_documentali', 'scollega', $where$x.dichiarazione_sovrapposta_id in (select id from clean_pn) and x.collegamento_id not in (select id from clean_b)$where$);

create table privato.recupero_contabile_20261127 (
    tabella text not null,
    azione text not null,
    riga jsonb not null
);
alter table privato.recupero_contabile_20261127 enable row level security;

do $verifica_backup$
declare
    voce record;
    attese bigint;
    copiate bigint;
begin
    if has_schema_privilege('anon','privato','usage')
        or has_schema_privilege('authenticated','privato','usage')
        or has_table_privilege('anon','privato.recupero_contabile_20261127','select')
        or has_table_privilege('authenticated','privato.recupero_contabile_20261127','select') then
        raise exception 'La copia di recupero non è riservata';
    end if;
    for voce in select * from clean_scope loop
        execute format('select count(*) from public.%I x where %s', voce.tabella, voce.criterio) into attese;
        execute format('insert into privato.recupero_contabile_20261127 select %L, %L, to_jsonb(x) from public.%I x where %s',
            voce.tabella, voce.azione, voce.tabella, voce.criterio);
        get diagnostics copiate = row_count;
        if copiate <> attese then
            raise exception 'Copia incompleta: % (% attese, % copiate)', voce.tabella, attese, copiate;
        end if;
    end loop;
    if exists(select 1 from public.rimborsi_carte_personali where prima_nota_id in (select id from clean_pn))
        or exists(select 1 from public.pagamenti_carte_personali where fattura_id in(select id from clean_f))
        or exists(select 1 from public.lotti where fattura_id in(select id from clean_f)
            or riga_id in(select id from public.fatture_righe where fattura_id in(select id from clean_f))) then
        raise exception 'Nuovi collegamenti a pagamenti personali o lotti: interrompere';
    end if;
end
$verifica_backup$;

create temporary table clean_saldi_2026 on commit drop as select count(*) as n, md5(string_agg(concat_ws('|',movimento_id,data,entrata,uscita,saldo), ',' order by seq,assegno_id)) as hash from public.prima_nota_banca_libro where data>=date '2026-01-01' and data<date '2027-01-01';


update public.prima_nota x set fattura_id=null where x.fattura_id in (select id from clean_f) and x.id not in (select id from clean_pn);
update public.preventivi_pagamenti x set fattura_id=null where x.fattura_id in (select id from clean_f);
update public.banca_verifiche_documentali x set dichiarazione_sovrapposta_id=null where x.dichiarazione_sovrapposta_id in (select id from clean_pn) and x.collegamento_id not in (select id from clean_b);

delete from public.banca_verifiche_documentali x where x.collegamento_id in (select id from clean_b);
delete from public.banca_collegamenti_conferme x where x.collegamento_id in (select id from clean_b);
delete from public.banca_collegamenti x where x.id in (select id from clean_b);
delete from public.prima_nota_prove x where x.prima_nota_id in (select id from clean_pn);
delete from public.prima_nota_storico x where x.prima_nota_id in (select id from clean_pn);
delete from public.collegamenti x where exists (select 1 from clean_links l where (l.tipo=x.da_tipo and l.chiave=x.da_id) or (l.tipo=x.a_tipo and l.chiave=x.a_id));
delete from public.prima_nota x where x.id in (select id from clean_pn);
delete from public.assegni_fatture x where x.fattura_id in (select id from clean_f);
delete from public.fatture_compensate x where x.fattura_id in (select id from clean_f) or x.nota_credito_id in (select id from clean_f);
delete from public.fatture_contanti_app x where x.fattura_id in (select id from clean_f);
delete from public.fatture_emesse_decisioni x where x.fattura_id in (select id from clean_f) or x.corrispettivo_id in (select id from clean_c);
delete from public.fatture_pdf_copie x where x.fattura_id in (select id from clean_f);
delete from public.noleggi_fatture_targa x where x.fattura_id in (select id from clean_f);
delete from public.provvisori_decisioni x where x.fattura_id in (select id from clean_f);
delete from public.fatture x where x.data < date '2026-01-01';
delete from public.corrispettivi x where x.data < date '2026-01-01';
delete from public.fatture_emesse x where x.data < date '2026-01-01';
delete from public.fatture_estere x where x.data < date '2026-01-01';

create or replace view public.prima_nota_banca_libro with (security_invoker=true) as
select libro.* from (
SELECT q.seq,
    q.movimento_id,
    q.data,
    q.descrizione,
    q.fornitore,
    q.fatture,
    q.entrata,
    q.uscita,
    q.saldo,
    ar.numero AS assegno_numero,
    ar.id AS assegno_id,
    COALESCE(ar.beneficiario, ar.fornitore) AS assegno_beneficiario,
    COALESCE(ar.fatture, ar.fatture_banca) AS assegno_fatture,
    ar.foto_fronte AS assegno_foto,
    ar.stato_ciclo AS assegno_stato
   FROM ( WITH ap AS (
                 SELECT e.saldo_iniziale AS v
                   FROM estratti e
                  WHERE e.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid
                  ORDER BY e.data_inizio
                 LIMIT 1
                ), m AS (
                 SELECT mb.id,
                    mb.data_contabile AS data,
                    mb.importo,
                    mb.descrizione,
                    e.data_inizio,
                    mb.riga
                   FROM movimenti_banca mb
                     JOIN estratti e ON e.id = mb.estratto_id
                  WHERE mb.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid
                )
         SELECT row_number() OVER (ORDER BY m.data, m.data_inizio, m.riga, m.id) AS seq,
            m.id AS movimento_id,
            m.data,
            "left"(m.descrizione, 160) AS descrizione,
            ( SELECT string_agg(DISTINCT s.denominazione, ' / '::text) AS string_agg
                   FROM banca_collegamenti b
                     JOIN fatture f ON f.id = b.fattura_id
                     JOIN soggetti s ON s.id = f.soggetto_id
                  WHERE b.movimento_id = m.id AND b.annullato_il IS NULL) AS fornitore,
            ( SELECT string_agg(DISTINCT f.numero, ', '::text) AS string_agg
                   FROM banca_collegamenti b
                     JOIN fatture f ON f.id = b.fattura_id
                  WHERE b.movimento_id = m.id AND b.annullato_il IS NULL) AS fatture,
            GREATEST(m.importo, 0::numeric) AS entrata,
            GREATEST(- m.importo, 0::numeric) AS uscita,
            ((( SELECT ap.v
                   FROM ap)) + sum(m.importo) OVER (ORDER BY m.data, m.data_inizio, m.riga, m.id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW))::numeric(14,2) AS saldo
           FROM m) q
     LEFT JOIN assegni_registro ar ON ar.movimento_id = q.movimento_id
) libro
where libro.data >= date '2026-01-01' and libro.data < date '2027-01-01';

create or replace view public.prima_nota_cassa_libro with (security_invoker=true) as
select libro.* from (
WITH ap AS (
         SELECT COALESCE(( SELECT r_1.importo
                   FROM cassa_riporti r_1
                  WHERE r_1.anno = 2026 AND r_1.annullato_il IS NULL), 0::numeric) AS v
        ), r AS (
         SELECT c.data,
            1 AS ordine,
            'corrispettivi'::text AS tipo,
            NULL::text AS fornitore,
            'Corrispettivi contanti'::text AS dettaglio,
            sum(contanti_effettivi(c.*)) AS importo,
            0::bigint AS chiave,
            NULL::text AS nota,
            NULL::text AS esito
           FROM corrispettivi c
          WHERE c.data >= '2026-01-01'::date
          GROUP BY c.data
         HAVING sum(contanti_effettivi(c.*)) <> 0::numeric
        UNION ALL
         SELECT p.data,
            2,
            'pagamento'::text AS text,
            s.denominazione,
            ('Fattura '::text || COALESCE(f.numero, '–'::text)) || COALESCE(' · '::text || p.metodo, ''::text),
            p.importo,
            p.id,
            p.nota,
            p.esito
           FROM prima_nota p
             LEFT JOIN fatture f ON f.id = p.fattura_id
             LEFT JOIN soggetti s ON s.id = f.soggetto_id
          WHERE p.registro = 'cassa'::text AND p.annullato_il IS NULL AND p.data >= '2026-01-01'::date
        UNION ALL
         SELECT m.data_contabile,
            3,
            'versamento'::text AS text,
            NULL::text AS text,
            'Versamento in banca'::text AS text,
            - m.importo,
            m.id,
            "left"(m.descrizione, 160) AS "left",
            NULL::text AS text
           FROM movimenti_banca m
          WHERE m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid AND m.descrizione ~~* '%vers%contanti%'::text AND m.data_contabile >= '2026-01-01'::date
        )
 SELECT row_number() OVER (ORDER BY data, ordine, chiave) AS seq,
    data,
    tipo,
    fornitore,
    dettaglio,
    GREATEST(importo, 0::numeric) AS entrata,
    GREATEST(- importo, 0::numeric) AS uscita,
    ((( SELECT ap.v
           FROM ap)) + sum(importo) OVER (ORDER BY data, ordine, chiave ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW))::numeric(14,2) AS saldo,
    nota,
    esito
   FROM r
) libro
where libro.data >= date '2026-01-01' and libro.data < date '2027-01-01';

do $verifica_registri$
begin
    if exists(select 1 from public.fatture where data<date '2026-01-01')
        or exists(select 1 from public.fatture_emesse where data<date '2026-01-01')
        or exists(select 1 from public.fatture_estere where data<date '2026-01-01')
        or exists(select 1 from public.corrispettivi where data<date '2026-01-01')
        or exists(select 1 from public.prima_nota where registro in ('cassa','banca') and data<date '2026-01-01') then
        raise exception 'Sono rimaste righe nel perimetro storico';
    end if;
    if exists((select * from clean_saldi_2026) except (select count(*) as n, md5(string_agg(concat_ws('|',movimento_id,data,entrata,uscita,saldo), ',' order by seq,assegno_id)) as hash from public.prima_nota_banca_libro where data>=date '2026-01-01' and data<date '2027-01-01')) then
        raise exception 'I movimenti o i saldi banca del 2026 sono cambiati';
    end if;
end
$verifica_registri$;
