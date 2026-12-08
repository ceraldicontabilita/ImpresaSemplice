alter table public.tributi_f24_abbinamenti drop constraint tributi_f24_abbinamenti_esito_check;
alter table public.tributi_f24_abbinamenti add constraint tributi_f24_abbinamenti_esito_check check (esito in ('pagato_trovato_in_cassetto','pagato_importo_diverso','pagato_con_altro_anno','pagato_con_altro_codice','pagato_in_ritardo','pagato_parziale_differenza','abbinamento_debole','non_trovato'));
