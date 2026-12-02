// Costruisce il sito da src/ a public/ (22/11/2026, tappa 1 della riprogettazione).
//   src/js/NN-nome.js  -> public/app.js   (tutti i file in ordine di nome, dentro l'unico blocco (() => { ... })())
//   src/css/*.css      -> public/stile.css
// e aggiorna in public/index.html il numero di versione (?v=…), così il telefono non tiene la copia vecchia.
// Uso:  node strumenti/costruisci_sito.js            costruisce
//       node strumenti/costruisci_sito.js --controlla  non scrive: esce con errore se public/ non corrisponde a src/
// REGOLA: si modifica solo src/ (e public/index.html per l'HTML); dopo ogni modifica si lancia il comando e si committa anche public/app.js e public/stile.css.
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const radice = path.join(__dirname, '..');
const leggi = (cartella, estensione) => fs.readdirSync(path.join(radice, cartella)).filter((f) => f.endsWith(estensione)).sort()
  .map((f) => fs.readFileSync(path.join(radice, cartella, f), 'utf8')).join('');
const app = '(() => {\n' + leggi('src/js', '.js') + '})();\n';
const stile = leggi('src/css', '.css');
const versione = (t) => crypto.createHash('sha1').update(t).digest('hex').slice(0, 8);
const indiceFile = path.join(radice, 'public/index.html');
let indice = fs.readFileSync(indiceFile, 'utf8');
const nuovo = indice
  .replace(/app\.js\?v=[0-9a-f]+/, 'app.js?v=' + versione(app))
  .replace(/stile\.css\?v=[0-9a-f]+/, 'stile.css?v=' + versione(stile));
const attuali = { 'public/app.js': app, 'public/stile.css': stile, 'public/index.html': nuovo };
const moduliCassa = ['00-antebase.js', '08z-trasporto-epson.js', '09b-cassa-pasticceria.js'];
const cassa = '(() => {\n' + moduliCassa.map(f => fs.readFileSync(path.join(radice, 'src/js', f), 'utf8')).join('') + '\ncpCarica();\n})();\n';
attuali['public/cassa-dipendente.js'] = cassa;
attuali['public/cassa-dipendente.html'] = fs.readFileSync(path.join(radice, 'public/cassa-dipendente.html'), 'utf8')
  .replace(/cassa-dipendente\.js\?v=[0-9a-f]+/, 'cassa-dipendente.js?v=' + versione(cassa))
  .replace(/stile\.css\?v=[0-9a-f]+/, 'stile.css?v=' + versione(stile));
if (process.argv.includes('--controlla')) {
  const diversi = Object.entries(attuali).filter(([f, t]) => !fs.existsSync(path.join(radice, f)) || fs.readFileSync(path.join(radice, f), 'utf8') !== t).map(([f]) => f);
  if (diversi.length) { console.error('NON allineati con src/: ' + diversi.join(', ') + '\nLancia: node strumenti/costruisci_sito.js'); process.exit(1); }
  console.log('public/ è allineato con src/'); process.exit(0);
}
Object.entries(attuali).forEach(([f, t]) => fs.writeFileSync(path.join(radice, f), t));
console.log('costruito: app.js ' + app.length + ' caratteri, stile.css ' + stile.length + ', versione ' + versione(app) + '/' + versione(stile));
