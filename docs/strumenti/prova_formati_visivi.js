const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const src=fs.readFileSync(__dirname+'/../../src/js/00-base.js','utf8');
const comuni=fs.readFileSync(__dirname+'/../../src/js/00-antebase.js','utf8');
const c={};vm.createContext(c);vm.runInContext(comuni+src.slice(src.indexOf('  const num'),src.indexOf('  let verso'))+'\nthis.f={euro,num,nomeMese,data};',c);
assert.equal(c.f.euro(null),'non indicato');assert.equal(c.f.euro(0),'0,00 €');assert.equal(c.f.euro('123.45'),'123,45 €');
for(const v of [NaN,Infinity,-Infinity,'testo','']) {assert.equal(c.f.euro(v),'Da verificare');assert.equal(c.f.num(v),'Da verificare');}
assert.equal(c.f.nomeMese('2027-01-01'),'gennaio 2027');for(const v of [null,undefined,'2027-00','2027-13','testo'])assert.equal(c.f.nomeMese(v),'Periodo da verificare');
console.log('Formati: zero distinto da assente e non valido; nessun NaN o mese undefined.');

assert.equal(c.f.data('2027-01-03'),'03/01/2027');assert.equal(c.f.data('testo'),'Data da verificare');
