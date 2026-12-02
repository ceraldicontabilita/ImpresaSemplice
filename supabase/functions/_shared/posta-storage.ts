const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = { apikey: service, Authorization: `Bearer ${service}` };
const tipi: Record<string, string> = {
  pdf:"application/pdf", xml:"application/xml", zip:"application/zip", p7m:"application/octet-stream",
  png:"image/png", jpg:"image/jpeg", jpeg:"image/jpeg", webp:"image/webp", txt:"text/plain", csv:"text/csv",
  docx:"application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  xlsx:"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
};

export async function conservaAllegatoStorage(nome: string, allegato: Uint8Array, messaggio: string) {
  const bytes = Uint8Array.from(allegato);
  if (bytes.length < 1 || bytes.length > 20000000) throw new Error("dimensione dell’allegato fuori dal limite");
  const hash = [...new Uint8Array(await crypto.subtle.digest("SHA-256", bytes))]
    .map(b => b.toString(16).padStart(2, "0")).join("");
  const ext = nome.match(/\.([a-z0-9]{2,5})$/i)?.[1]?.toLowerCase() ?? "bin";
  const mime = tipi[ext] || "application/octet-stream";
  const percorso = `altri/${hash}.${ext}`;
  const form = new FormData();
  form.append("metadata", JSON.stringify({ nome: nome.slice(0,255) }));
  form.append("cacheControl", "0");
  form.append("file", new Blob([bytes], {type:mime}), "allegato");
  const r = await fetch(`${base}/storage/v1/object/archivio-originali/${percorso}`, {
    method:"POST", headers:{...admin,"x-upsert":"false"}, body:form, signal:AbortSignal.timeout(20000),
  });
  if (!r.ok) {
    const e = await r.json().catch(() => ({}));
    if (r.status !== 409 && String(e.statusCode) !== "409" && e.code !== "ResourceAlreadyExists") {
      throw new Error(`Storage non disponibile: HTTP ${r.status}`);
    }
  } else await r.body?.cancel();
  const esito = await fetch(`${base}/rest/v1/posta_storage_inbox?on_conflict=sha256`, {
    method:"POST", signal:AbortSignal.timeout(10000),
    headers:{...admin,"Content-Type":"application/json",Prefer:"resolution=ignore-duplicates,return=representation"},
    body:JSON.stringify({sha256:hash,percorso,nome_file:nome.slice(0,255),mime,dimensione:bytes.length,
      provenienza:messaggio.slice(0,255),stato:/^(pdf|xml|p7m)$/.test(ext)?"attesa":"conservato"}),
  });
  if (!esito.ok) throw new Error(`Coda degli allegati non disponibile: HTTP ${esito.status}`);
  const nuovi = await esito.json();
  if (nuovi[0]?.percorso) return nuovi[0].percorso as string;
  const esistente = await fetch(`${base}/rest/v1/posta_storage_inbox?sha256=eq.${hash}&select=percorso`, {headers:admin,signal:AbortSignal.timeout(10000)});
  if (!esistente.ok) throw new Error("Originale già ricevuto, percorso da verificare");
  const record = (await esistente.json())?.[0];
  if (!record?.percorso) throw new Error("Originale già ricevuto, percorso non disponibile");
  return record.percorso as string;
}
