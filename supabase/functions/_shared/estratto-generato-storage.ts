const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const intest = { apikey: service, Authorization: `Bearer ${service}` };
const deposito = `${base}/storage/v1/object/archivio-originali`;

async function impronta(bytes: Uint8Array<ArrayBuffer>) {
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
  return [...digest].map((x) => x.toString(16).padStart(2, "0")).join("");
}

export async function conservaEstrattoStorage(nome: string, pdf: Uint8Array) {
  const bytes = Uint8Array.from(pdf);
  if (!bytes.length || bytes.length > 25_000_000) throw new Error("Dimensione del PDF fuori dal limite");
  const sha256 = await impronta(bytes);
  const url = `${deposito}/altri/${sha256}.pdf`;
  const form = new FormData();
  form.append("metadata", JSON.stringify({ nome }));
  form.append("cacheControl", "0");
  form.append("file", new Blob([bytes], { type: "application/pdf" }), "estratto.pdf");
  const scrittura = await fetch(url, {
    method: "POST", headers: { ...intest, "x-upsert": "false" }, body: form, signal: AbortSignal.timeout(20000),
  });
  if (scrittura.ok) {
    await scrittura.body?.cancel();
  } else {
    const errore = await scrittura.json().catch(() => ({}));
    if (scrittura.status !== 409 && String(errore.statusCode) !== "409" && errore.code !== "ResourceAlreadyExists") {
      throw new Error(`Scrittura del PDF in Storage: HTTP ${scrittura.status}`);
    }
  }

  const lettura = await fetch(url, { headers: intest, signal: AbortSignal.timeout(20000) });
  if (!lettura.ok) {
    await lettura.body?.cancel();
    throw new Error(`Verifica del PDF in Storage: HTTP ${lettura.status}`);
  }
  const salvato = new Uint8Array(await lettura.arrayBuffer());
  if (salvato.length !== bytes.length || await impronta(salvato) !== sha256) {
    throw new Error("Impronta del PDF salvato diversa dall’originale");
  }
  return sha256;
}
