const fs=require('node:fs');const {PGlite}=require('@electric-sql/pglite');
(async()=>{const db=new PGlite();const [schema,test]=fs.readFileSync(__dirname+'/test-presenze.sql','utf8').split('-- APPLICARE FIX QUI');
const extra=fs.readFileSync(__dirname+'/prova_hr_collegamenti.cjs','utf8').match(/await db.exec\(`([\s\S]*?)`\);/)[1].replace(/insert into dipendenti[^;]*;/,'');
await db.exec(schema);await db.exec(extra);
for(const f of [__dirname+'/../../supabase/migrations/20261201201727_presenze_missioni_riepilogo_consulente.sql',__dirname+'/../../supabase/migrations/20261201202218_presenze_rettifiche_missioni_comunicate.sql',process.argv[2] || (()=>{throw new Error('Passare il percorso della nuova migrazione HR come primo argomento')})()])await db.exec(fs.readFileSync(f,'utf8'));
await db.exec(test);await db.exec(fs.readFileSync(__dirname+'/test-presenze-rettifiche.sql','utf8'));
await db.close();console.log('PASS regressione: missioni, spese, conflitti, rettifica mese vuoto, move-out/move-back, snapshot e permessi con RPC v3');})().catch(e=>{console.error(e);process.exit(1)});
