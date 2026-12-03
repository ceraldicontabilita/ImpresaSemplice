import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { PGlite } from "@electric-sql/pglite";

const db = new PGlite();
const sql = (query) => db.exec(query);
const primaRata = async () => (await db.query("select * from riscossione_rate_stato where n = 1")).rows[0];
const dichiara = (esito, revisione, n = 1) =>
  db.query("select riscossione_dichiara_rata('piano-prova', $1, $2, $3)", [n, esito, revisione]);

try {
  await sql(`
    create role anon;
    create role authenticated;
    create schema auth;
    create function auth.uid() returns uuid language sql as
      $$select nullif(current_setting('app.utente', true), '')::uuid$$;
    create function public.ammesso() returns boolean language sql as
      $$select current_setting('app.ammesso', true) = 'si'$$;
    create table public.riscossione_rate (
      protocollo text, n integer, scadenza date, quota_capitale numeric,
      quota_mora numeric, quota_interessi numeric, quota_compensi numeric, spese numeric,
      importo numeric, stato text, pagata_il date, importo_pagato numeric, via text,
      movimento_id bigint, f24_id uuid, ricevuta_documento_id uuid, nota text,
      collegata_il timestamptz, primary key (protocollo, n)
    );
    insert into riscossione_rate (protocollo, n, scadenza, importo, stato)
      values ('piano-prova', 1, '2016-05-08', 280.10, 'da_associare'),
             ('piano-prova', 2, '2016-06-08', 280.13, 'pagata');
    update riscossione_rate set pagata_il = '2016-06-08', movimento_id = 111
      where n = 2;
    create view public.riscossione_rate_stato with (security_invoker = true) as
      select r.*, r.stato = 'da_associare' and r.scadenza < current_date as scaduta_senza_pagamento
      from riscossione_rate r;
    grant select on riscossione_rate, riscossione_rate_stato to authenticated;
  `);
  await sql(readFileSync(new URL("../../supabase/migrations/20261203062646_riscossione_esito_manuale.sql", import.meta.url), "utf8"));
  await sql("set role anon");
  await assert.rejects(() => dichiara("pagata", 0), /permission denied/);
  await sql("set role authenticated");
  await assert.rejects(() => dichiara("pagata", 0), /Accesso non consentito/);
  await sql("set app.utente = '8c806efd-6f4a-4fdb-a2d2-56bd63381d35'; set app.ammesso = 'no'");
  await assert.rejects(() => dichiara("pagata", 0), /Accesso non consentito/);
  await sql("set app.ammesso = 'si'");
  await assert.rejects(() => dichiara("pagata", 0, 3), /Rata non trovata/);
  await assert.rejects(() => dichiara("da_pagare", 0, 2), /già registrato/);
  await assert.rejects(() => dichiara("altro", 0), /non valida/);
  assert.equal((await primaRata()).esito_manuale, null);
  await dichiara("pagata", 0);
  await dichiara("pagata", 0);
  const dichiarata = await primaRata();
  assert.equal(dichiarata.esito_manuale, "pagata");
  assert.equal(dichiarata.revisione_manuale, 1);
  assert.equal(dichiarata.stato, "da_associare");
  for (const campo of ["pagata_il", "importo_pagato", "movimento_id", "f24_id", "ricevuta_documento_id"]) {
    assert.equal(dichiarata[campo], null);
  }
  await assert.rejects(() => dichiara("da_pagare", 0), /scelta è cambiata/);
  await dichiara("da_pagare", 1);
  assert.equal((await primaRata()).esito_manuale, "da_pagare");
  await dichiara("da_verificare", 2);
  assert.equal((await primaRata()).esito_manuale, "da_verificare");
  const { rows } = await db.query("select dichiarazioni_pagamento from riscossione_rate where n = 1");
  assert.deepEqual(rows[0].dichiarazioni_pagamento.map((evento) => evento.esito), ["pagata", "da_pagare", "da_verificare"]);
  for (const evento of rows[0].dichiarazioni_pagamento) {
    assert.equal(evento.autore, "8c806efd-6f4a-4fdb-a2d2-56bd63381d35");
    assert.ok(Date.parse(evento.registrato_il));
  }
  const registrata = (await db.query("select * from riscossione_rate_stato where n = 2")).rows[0];
  assert.equal(registrata.movimento_id.toString(), "111");
  assert.equal(registrata.esito_manuale, null);
  console.log("Esito manuale rate: autorizzazione, storico, ripetizioni, conflitti e prove rispettati");
} finally {
  await db.close();
}
