// Esegue il pannello con residui parziali e metodo assente, poi esercita entrambi i filtri.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const pagina = fs.readFileSync(path.join(__dirname, "../../src/js/16-da-pagare.js"), "utf8");
const nodi = {};
const $ = (id) => nodi[id] ||= { value:"", addEventListener(){}, replaceChildren(){}, append(){} };
const righe = [
  { fornitore:"Alfa", numero:"1", importo:40, metodo:"misto", stato:"pagata_in_parte" },
  { fornitore:"Beta", numero:"2", importo:25, metodo:null, stato:"senza_metodo" },
];
let vista;
const contesto = { $, righe, ricercaPulita:n=>n.value, norm2:s=>s.toLowerCase(), euro:String,
  tabellaGC:(col, vis)=>{ vista = { col, vis }; } };
vm.createContext(contesto);
vm.runInContext(pagina + "\ndaPagare=righe; disegnaDaPagare()", contesto);
assert.equal($("dp-tot").textContent,"65");
assert.equal($("dp-np").textContent,1);
assert.equal($("dp-nu").textContent,1);
assert.equal(vista.col.find(c=>c.t==="Metodo del fornitore").v(righe[1]),"non scritto");
$("dp-stato").value="pagata_in_parte";
vm.runInContext("disegnaDaPagare()", contesto);
assert.equal(vista.vis.length,1);
assert.equal(vista.vis[0].importo,40);
$("dp-stato").value="";
$("dp-cerca").value="beta";
vm.runInContext("disegnaDaPagare()", contesto);
assert.equal(vista.vis.length,1);
assert.equal(vista.vis[0].numero,"2");
console.log("Da pagare: residui, metodo, stato e ricerca verificati.");
