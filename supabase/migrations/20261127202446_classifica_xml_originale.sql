create function public.classifica_xml_originale(p_base64 text)
returns text
language plpgsql
stable
set search_path to ''
as $function$
declare
  contenuto xml;
  testo text;
begin
  if current_user not in ('service_role', 'postgres') then
    raise insufficient_privilege using message = 'accesso non consentito';
  end if;

  if p_base64 is null or length(p_base64) > 26666668 then return 'altri'; end if;
  begin
    testo := ltrim(public.testo_da_bytes(decode(p_base64, 'base64')), U&'\FEFF' || E' \r\n\t');
    contenuto := xmlparse(document testo);
  exception when data_exception then
    return 'altri';
  end;

  if (xpath('local-name(/*)', contenuto))[1]::text = 'FatturaElettronica' then
    return 'fatture';
  end if;
  if xpath_exists('/*[local-name()="DatiCorrispettivi"]/*[local-name()="DatiRT"]', contenuto) then
    return 'corrispettivi';
  end if;
  return 'altri';
end
$function$;

grant execute on function public.classifica_xml_originale(text) to service_role;

update public.fonti_dati
set associazione = 'Impronta SHA-256. Fatture e corrispettivi RT riconosciuti dal tracciato XML e registrati con il lettore gi� in uso. Certificazioni associate a un fornitore censito.',
    aggiornato_il = now()
where chiave = 'archivio_originali';
