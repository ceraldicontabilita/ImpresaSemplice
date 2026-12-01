// Solo PostgreSQL WASM in memoria, nessuna connessione al database aziendale.
// npm install --prefix /tmp/audit-allergeni-test @electric-sql/pglite
const { PGlite } = require('@electric-sql/pglite');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const migration = fs.readFileSync(__dirname+'/../../supabase/migrations/20261201201731_ricetta_allergeni_conferma_collegata.sql','utf8');
const a='00000000-0000-0000-0000-000000000001';
const b='00000000-0000-0000-0000-000000000002';
(async()=>{
  const db=new PGlite();
  await db.exec(`create table public.prodotti(id bigint primary key,ricetta_id uuid,allergeni text[],tracce text[],allergeni_fonte text,allergeni_confermati boolean,aggiornato_il timestamptz);
    create table public.ricette_ingredienti(id bigint primary key,ricetta_id uuid,ordine integer,testo text,nome_nostro_id uuid,quantita numeric,unita text,nome_proposto text);`);
  await db.exec(migration);
  await db.exec(migration); // installazione ripetibile, senza eliminare trigger
  await db.exec(`insert into prodotti values
    (1,'${a}',array['glutine'],array['latte'],'fonte originale',true,'2020-01-01'),
    (2,'${b}',array['uova'],array[]::text[],'altra fonte',true,'2020-01-01');
    insert into ricette_ingredienti values(1,'${a}',1,'Farina',null,100,'g',null);`);
  const rows=async()=> (await db.query('select * from prodotti order by id')).rows;
  const confirm=()=>db.exec("update prodotti set allergeni_confermati=true,aggiornato_il='2020-01-01'");
  const preserved=async()=>{
    const r=await rows();assert.deepEqual(r[0].allergeni,['glutine']);assert.deepEqual(r[0].tracce,['latte']);assert.equal(r[0].allergeni_fonte,'fonte originale');
  };
  let r=await rows();assert.equal(r[0].allergeni_confermati,false);assert.equal(r[1].allergeni_confermati,true);
  await confirm();
  await db.exec('update ricette_ingredienti set quantita=quantita,ordine=2,nome_proposto=\'Altra proposta\' where id=1');
  r=await rows();assert.equal(r[0].allergeni_confermati,true);assert.equal(new Date(r[0].aggiornato_il).getUTCFullYear(),2020);
  for(const set of ["quantita=101","unita='kg'","testo='Farina nuova'",`nome_nostro_id='${b}'`]){
    await confirm();await db.exec('update ricette_ingredienti set '+set+' where id=1');
    r=await rows();assert.equal(r[0].allergeni_confermati,false);assert.equal(r[1].allergeni_confermati,true);assert.ok(new Date(r[0].aggiornato_il).getUTCFullYear()>2020);await preserved();
  }
  await confirm();await db.exec(`update ricette_ingredienti set ricetta_id='${b}' where id=1`);
  r=await rows();assert.ok(r.every(x=>!x.allergeni_confermati));
  await confirm();await db.exec('delete from ricette_ingredienti where id=1'); // SOLO fixture locale
  r=await rows();assert.equal(r[0].allergeni_confermati,true);assert.equal(r[1].allergeni_confermati,false);
  await confirm();await db.exec(`update prodotti set ricetta_id='${b}',allergeni_confermati=true where id=1`);
  r=await rows();assert.equal(r[0].allergeni_confermati,false);assert.equal(r[1].allergeni_confermati,true);await preserved();
  await confirm();await db.exec('update prodotti set ricetta_id=ricetta_id where id=1');
  r=await rows();assert.equal(r[0].allergeni_confermati,true);
  await db.exec('update prodotti set ricetta_id=null where id=1');
  r=await rows();assert.equal(r[0].allergeni_confermati,false);
  await confirm();await db.exec(`insert into ricette_ingredienti values(2,'${b}',1,'Uovo',null,1,'pz',null)`);
  // La verifica aperta prima della modifica non deve poter confermare la composizione nuova.
  const stale=await db.query("update prodotti set allergeni_confermati=true where id=2 and aggiornato_il='2020-01-01' returning id");
  assert.equal(stale.rows.length,0);
  await preserved();await db.close();
  console.log('PASS: inserimento, variazioni effettive, no-op/ordine/proposta, spostamento, rimozione, cambio/scollegamento ricetta, fonti preservate e conferma obsoleta. Solo DB locale in memoria.');
})().catch(e=>{console.error(e);process.exitCode=1;});
