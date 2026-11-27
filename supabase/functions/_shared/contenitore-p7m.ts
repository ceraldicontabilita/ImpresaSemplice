type Nodo = { tag: number; inizio: number; fine: number; prossimo: number };
function leggiNodo(bytes: Uint8Array, offset: number, profondita = 0): Nodo {
  if (profondita > 24 || offset + 2 > bytes.length) throw new Error("CMS troncato");
  const tag = bytes[offset++];
  if ((tag & 31) === 31) {
    while ((bytes[offset++] & 128) !== 0) {
      if (offset >= bytes.length) throw new Error("tag CMS incompleto");
    }
  }
  if (offset >= bytes.length) throw new Error("lunghezza CMS assente");
  let lunghezza = bytes[offset++];
  const inizioLunghezza = offset;
  if (lunghezza === 128) {
    if (!(tag & 32)) throw new Error("lunghezza CMS indefinita");
    const inizio = offset;
    while (offset + 1 < bytes.length && (bytes[offset] !== 0 || bytes[offset + 1] !== 0)) {
      offset = leggiNodo(bytes, offset, profondita + 1).prossimo;
    }
    if (offset + 1 >= bytes.length) throw new Error("CMS senza terminatore");
    return { tag, inizio, fine: offset, prossimo: offset + 2 };
  }
  if (lunghezza > 128) {
    const ottetti = lunghezza - 128;
    if (ottetti > 4 || inizioLunghezza + ottetti > bytes.length) throw new Error("lunghezza CMS non valida");
    lunghezza = 0;
    for (let i = 0; i < ottetti; i++) lunghezza = lunghezza * 256 + bytes[offset++];
  }
  const fine = offset + lunghezza;
  if (fine > bytes.length) throw new Error("CMS troncato");
  return { tag, inizio: offset, fine, prossimo: fine };
}
function nodiFigli(bytes: Uint8Array, nodo: Nodo): Nodo[] {
  const figli: Nodo[] = [];
  for (let posizione = nodo.inizio; posizione < nodo.fine;) {
    const figlio = leggiNodo(bytes, posizione);
    if (figlio.prossimo > nodo.fine || figli.length >= 32) throw new Error("struttura CMS non valida");
    figli.push(figlio);
    posizione = figlio.prossimo;
  }
  return figli;
}
export function estraiP7m(bytes: Uint8Array): Uint8Array | null {
  if (bytes.length > 20_000_000) return null;
  try {
    if (bytes[0] !== 0x30) {
      const base64 = new TextDecoder().decode(bytes).replace(/-----[^-]+-----|\s+/g, "");
      if (!base64.startsWith("MI")) return null;
      bytes = Uint8Array.from(atob(base64), (c) => c.charCodeAt(0));
    }
    const [id, corpo] = nodiFigli(bytes, leggiNodo(bytes, 0));
    const oid = [...bytes.subarray(id.inizio, id.fine)].map((b) => b.toString(16).padStart(2, "0")).join("");
    if (oid !== "2a864886f70d010702") return null;
    const [firmato] = nodiFigli(bytes, corpo);
    const [, , contenuto] = nodiFigli(bytes, firmato);
    const [, esplicito] = nodiFigli(bytes, contenuto);
    const [octet] = nodiFigli(bytes, esplicito);
    const parti: Uint8Array[] = [];
    function leggiOttetti(nodo: Nodo, profondita = 0) {
      if (profondita > 20) throw new Error("contenuto CMS annidato");
      if (nodo.tag === 4) parti.push(bytes.subarray(nodo.inizio, nodo.fine));
      else if (nodo.tag === 36) {
        for (const figlio of nodiFigli(bytes, nodo)) leggiOttetti(figlio, profondita + 1);
      } else throw new Error("contenuto CMS non valido");
    }
    leggiOttetti(octet);
    const xml = new Uint8Array(parti.reduce((somma, parte) => somma + parte.length, 0));
    let offset = 0;
    for (const parte of parti) { xml.set(parte, offset); offset += parte.length; }
    return xml;
  } catch { return null; }
}
export async function impronta(bytes: Uint8Array): Promise<string> {
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", Uint8Array.from(bytes)));
  return [...hash].map((b) => b.toString(16).padStart(2, "0")).join("");
}
