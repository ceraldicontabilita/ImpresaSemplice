// Dati sintetici per il partitario. Un pagamento di novembre copre una busta di ottobre.
(() => {
  const createClient = window.supabase.createClient;
  const persona = { dipendente_id: "paghe-prova", dipendente: "Persona paghe di prova", nel_perimetro: true };
  const pagamento = (partitario_id, data, importo, extra = {}) => ({ ...persona, partitario_id, data, importo, ...extra });
  const scritture = {
    paghe_cedolini: [{ ...persona, partitario_id: 501, anno: 2026, mese: 10, netto: 100, dovuto: 100 }],
    paghe_pagamenti: [
      pagamento(601, "2026-11-08", 60, { certezza: "certo" }),
      pagamento(602, "2026-11-18", 20, { certezza: "certo" }),
      pagamento(603, "2026-11-20", 5, { escluso: true }),
    ],
    cedolini_abbinamenti: [
      { id: 1, cedolino_id: 501, pagamento_id: 601, importo: 40, valido: true, metodo: "somma" },
      { id: 2, cedolino_id: 501, pagamento_id: 602, importo: 20, valido: false, metodo: "finestra" },
      { id: 3, cedolino_id: 501, pagamento_id: 603, importo: 5, valido: true, metodo: "esatto" },
    ],
  };
  window.supabase.createClient = (...args) => {
    const client = createClient(...args);
    const from = client.from;
    client.from = (table) => {
      if (!Object.hasOwn(scritture, table)) return from(table);
      let rows = scritture[table];
      const query = {
        select: () => query,
        order: () => query,
        range: (first, last) => { rows = rows.slice(first, last + 1); return query; },
        eq: (name, value) => { rows = rows.filter((row) => row[name] === value); return query; },
        then: (resolve, reject) => Promise.resolve({ data: rows, error: null }).then(resolve, reject),
      };
      return query;
    };
    return client;
  };
})();
