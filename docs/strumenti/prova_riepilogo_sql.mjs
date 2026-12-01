// Solo database PostgreSQL WASM isolato; npm install --no-save @electric-sql/pglite
import {PGlite} from '@electric-sql/pglite';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL(p,import.meta.url),'utf8');
const db=new PGlite();
const [setup,checks]=read('./test-presenze.sql').split('-- APPLICARE FIX QUI');
await db.exec(setup);
await db.exec(read('../../supabase/migrations/20261201201727_presenze_missioni_riepilogo_consulente.sql'));
await db.exec(checks);
await db.exec(read('../../supabase/migrations/20261201202218_presenze_rettifiche_missioni_comunicate.sql'));
await db.exec(read('./test-presenze-rettifiche.sql'));
await db.close();
console.log('Riepiloghi, snapshot e rettifiche: verifiche SQL superate.');
