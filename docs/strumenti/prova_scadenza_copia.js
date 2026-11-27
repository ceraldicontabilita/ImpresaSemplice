// Verifica il rinnovo delle liste durante l'uso quotidiano, senza accedere a Supabase.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

async function prova() {
  const sorgente = fs.readFileSync(path.join(__dirname, '../../src/js/01-copia-locale-delle-liste-che-crescono.js'), 'utf8');
  const inizio = Date.UTC(2026, 0, 1);
  let ora = inizio;
  class Orologio extends Date { static now() { return ora; } }

  let righe = [{ id: 1, anno: 2018 }, { id: 2, anno: 2026 }];
  let copia = { segno: '2025-12-31T00:00:00Z', ultimo: 2026, scritto: ora, righe: [] };
  function from(tabella) {
    let dati = tabella === 'liste_modifiche' ? [] : righe;
    const query = {
      select() { return query; }, eq() { return query; }, order() { return query; },
      limit() { return Promise.resolve({ data: dati }); },
      gte(campo, valore) { dati = dati.filter(r => r[campo] >= valore); return query; },
      range(da, a) { return Promise.resolve({ data: dati.slice(da, a + 1) }); }
    };
    return query;
  }

  const ctx = vm.createContext({ Date: Orologio, db: { from } });
  const api = vm.runInContext(sorgente + '\n;({ COPIA, listaCopia });', ctx);
  api.COPIA.leggi = async () => copia;
  api.COPIA.scrivi = async (_, valore) => { copia = valore; };
  const leggi = () => api.listaCopia({ nome: 'prova', lista: 'prova', tabella: 'righe', colData: 'anno', colChiave: 'id' });
  assert.equal((await leggi()).data.length, 2, 'una copia precedente alla modifica va riletta per intero');
  righe = righe.filter(r => r.id !== 1);
  for (let giorno = 1; giorno <= 31; giorno++) {
    ora = inizio + giorno * 86400000;
    const { data } = await leggi();
    assert.equal(data.length, giorno < 30 ? 2 : 1, 'rinnovo completo al giorno ' + giorno);
  }
  console.log('Copia locale verificata per 31 aperture giornaliere.');
}
prova().catch(e => { console.error(e); process.exitCode = 1; });
