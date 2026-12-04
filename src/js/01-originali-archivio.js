  // Gli ID pregressi identificano il documento; il file si legge solo da Storage.
  function originaleArchivioUrl(id, scarica = false) {
    return new URL("/archivio-originali.html?origine=" + encodeURIComponent(id) + (scarica ? "&scarica=1" : ""), location.origin).href;
  }
  function originaleArchivioUrlDaProvenienza(url) {
    const u = new URL(url);
    const id = u.searchParams.get("id") || u.pathname.match(/\/file\/d\/([^/]+)/)?.[1];
    return id ? originaleArchivioUrl(id) : "/archivio-originali.html";
  }
  function originaleArchivioDocumentoUrl(documento, origine, scarica = false) {
    return documento ? new URL("/archivio-originali.html?documento=" + encodeURIComponent(documento) + (scarica ? "&scarica=1" : ""), location.origin).href : originaleArchivioUrl(origine, scarica);
  }
