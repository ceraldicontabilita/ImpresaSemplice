import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '@electric-sql/pglite';

const db = new PGlite();
const today = `(now() at time zone 'Europe/Rome')::date`;
const ricetta = `'00000000-0000-0000-0000-000000000001'`;
const ricettaPeso = `'00000000-0000-0000-0000-000000000002'`;
const canonico = `'00000000-0000-0000-0000-000000000003'`;
const asporto = `'00000000-0000-0000-0000-000000000004'`;
const voucher = `'00000000-0000-0000-0000-000000000005'`;
const struttura = `'00000000-0000-0000-0000-000000000006'`;
const voucherStorico = `'00000000-0000-0000-0000-000000000007'`;
const valore = async (sql) => Object.values((await db.query(sql)).rows[0])[0];

try {
  await db.exec(`
    create role authenticated;
    create schema auth;
    create schema privato;
    create function auth.jwt() returns jsonb language sql as $$select '{"email":"prova"}'::jsonb$$;
    create function ammesso() returns boolean language sql as $$select current_setting('app.ammesso', true) is distinct from 'no'$$;
    create table albero_tabelle(tabella text primary key,ramo text,ruolo text,nota text);
    create table albero_relazioni(da_tabella text,da_colonna text,a_tabella text,a_colonna text,protezione text,nota text,primary key(da_tabella,da_colonna));
    create table fonti_dati(chiave text primary key,gruppo text,dato text,arriva_da text,si_legge_da text,tabelle text,viste text,pagine text,associazione text);
    create table ricette(id uuid primary key,nome text,semilavorato boolean,peso_pezzo_g numeric);
    create table prodotti(id bigint primary key,nome text,ricetta_id uuid references ricette(id));
    create table prodotti_nome_nostro(prodotto_id bigint primary key,nome_nostro_id uuid,grammi_pezzo numeric);
    create table menu_ordini(id bigint primary key,stato text,aggiornato_il timestamptz,annullato_motivo text,pagato boolean);
    create table menu_ordini_righe(id bigint primary key,ordine_id bigint,prodotto_id bigint,nome text,quantita int);
    create table menu_ordini_storico(ordine_id bigint,da text,a text,motivo text,utente text);
    create table bb_asporto(id uuid primary key,codice text,struttura_id uuid,giorno date,stato text,impegnato numeric,addebitato numeric,consegnato_il timestamptz);
    create table bb_asporto_righe(id bigint primary key,asporto_id uuid,prodotto_id bigint,nome text,prezzo numeric,quantita int,consegnata int);
    create table bb_voucher(id uuid primary key,codice text,struttura_id uuid,stato text,usato_il timestamptz,importo numeric,supplemento numeric,principale_id bigint,bevanda_id bigint,scelta text,camera text,servizio text);
    create table bb_movimenti_wallet(struttura_id uuid,tipo text,importo numeric,asporto_id uuid unique,voucher_id uuid unique);
    create table bb_notifiche(struttura_id uuid,testo text);
    create table produzioni(id bigint primary key,ricetta_id uuid,unita text,data_produzione date,scadenza date,quantita numeric,destinazione text,stato text,lotto_codice text);
    create table banco_invii(id bigint primary key,ricetta_id uuid,data date,annullato_il timestamptz);
    create table banco_invio_lotti(invio_id bigint,produzione_id bigint,quantita numeric);
    create table banco_vendite(data date,ricetta_id uuid,unita text,venduti numeric);
    create table magazzino_movimenti(riga_id bigint,tipo text,quantita numeric,unita text,metodo text,origine text,chiave uuid,operatore text,creato_il timestamptz default now());
    create table magazzino_lotti(riga_id bigint,nome_nostro_id uuid);
    create table magazzino_conteggi(riga_id bigint,contato_il timestamptz);
    create function magazzino_scarica_interna(uuid,numeric,text,text,uuid,text) returns jsonb language plpgsql as $$
    begin
      if $3='pezzi' then return '{"esito":"giacenza_insufficiente"}'; end if;
      assert $3='massa', 'famiglia della conversione peso';
      insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore)
      values (50,'scarico',$2/1000,'kg','fifo',$4,$5,$6);
      return '{"esito":"scaricato"}';
    end $$;
    grant select on produzioni to authenticated;
    insert into ricette values (${ricetta},'Focaccia',false,120),(${ricettaPeso},'Torta',false,90);
    insert into prodotti values (1,'Focaccia',${ricetta}),(2,'Senza canonico',null),(3,'Torta',${ricettaPeso}),(4,'Diretto con peso',null);
    insert into prodotti_nome_nostro values (4,${canonico},20);
    insert into magazzino_lotti values (50,${canonico});
    insert into produzioni values
      (1,${ricetta},'pz',${today}-2,${today}+1,5,'riserve','registrata','vecchio'),
      (2,${ricetta},'pz',${today},null,4,'banco','registrata','oggi'),
      (3,${ricetta},'pz',${today}-1,${today}-1,99,'riserve','registrata','scaduto'),
      (4,${ricettaPeso},'kg',${today},null,0.5,'banco','registrata','peso');
    insert into banco_invii values (1,${ricetta},${today},null),(2,${ricetta},${today},null);
    insert into banco_invio_lotti values (1,1,2),(2,3,99);
  `);
  await db.exec(readFileSync(new URL('../../supabase/migrations/20261202021253_banco_consumi_consegne.sql', import.meta.url), 'utf8'));
  await db.exec(readFileSync(new URL('../../supabase/migrations/20261202022137_storno_menu_serializza_conta_fisica.sql', import.meta.url), 'utf8'));
  await db.exec(readFileSync(new URL('../../supabase/migrations/20261202022724_ripristina_testi_consumi_banco.sql', import.meta.url), 'utf8'));
  await db.exec(`
    insert into menu_ordini (id,stato,pagato) values (1,'pronto',true),(2,'pronto',false),(3,'pronto',false),(4,'pronto',false);
    insert into menu_ordini_righe values
      (1,1,1,'Focaccia',4),(2,1,2,'Senza canonico',1),(3,1,null,'Coperto',3),
      (4,2,4,'Diretto con peso',1),(5,2,1,'Focaccia',3),(6,3,4,'Diretto con peso',3),(7,4,3,'Torta',2);
  `);
  await db.exec("select ordine_stato(1,'completato'); select ordine_stato(1,'completato');");
  assert.equal(await valore('select count(*)::int from banco_consumi'), 2);
  assert.equal(await valore('select count(*)::int from banco_consumi where esito=\'da_collegare\''), 1);
  assert.deepEqual((await db.query('select produzione_id::int,quantita::int from banco_consumo_lotti order by produzione_id')).rows,
    [{ produzione_id: 1, quantita: 2 }, { produzione_id: 2, quantita: 2 }]);
  await assert.rejects(db.exec("select ordine_stato(2,'completato')"), /Banco insufficiente/);
  assert.equal(await valore('select stato from menu_ordini where id=2'), 'pronto');
  assert.equal(await valore('select count(*)::int from magazzino_movimenti'), 0);
  await assert.rejects(db.exec('update banco_invii set annullato_il=now() where id=1'), /Lotto già utilizzato/);
  await assert.rejects(db.exec("update produzioni set stato='annullata' where id=2"), /Lotto già utilizzato/);
  await assert.rejects(db.exec(`insert into banco_vendite values (${today},${ricetta},'pz',3)`), /già state registrate consegne/);
  await assert.rejects(db.exec("select ordine_stato(1,'annullato','motivo')"), /non si passa/);
  await db.exec("select ordine_stato(1,'storna_consegna','rimasti al banco'); select ordine_stato(1,'storna_consegna','ripetuto');");
  assert.equal(await valore("select count(*)::int from banco_consumi where annullato_motivo='rimasti al banco'"), 2);
  assert.equal(await valore('select count(*)::int from banco_vendite_registrate'), 0);
  assert.equal(await valore('select pagato from menu_ordini where id=1'), true);
  await db.exec("select ordine_stato(3,'completato'); select ordine_stato(3,'storna_consegna','consegna errata');");
  assert.equal(Number(await valore("select quantita from magazzino_movimenti where tipo='storno'")), 0.06);
  await db.exec(`insert into menu_ordini (id,stato,pagato) values (5,'pronto',false);
    insert into menu_ordini_righe values (8,5,4,'Diretto con peso',1);
    select ordine_stato(5,'completato');
    insert into magazzino_conteggi values (50,clock_timestamp());`);
  await assert.rejects(db.exec("select ordine_stato(5,'storna_consegna','dopo la conta')"), /già ricontata/);
  assert.equal(await valore('select stato from menu_ordini where id=5'), 'completato');
  assert.equal(await valore("select count(*)::int from magazzino_movimenti where tipo='storno'"), 1);
  await db.exec("select ordine_stato(4,'completato');");
  assert.equal(Number(await valore(`select consegnati from banco_vendite_registrate where ricetta_id=${ricettaPeso}`)), 0.18);

  await db.exec(`insert into bb_asporto (id,codice,struttura_id,giorno,stato,impegnato) values (${asporto},'ASPORTO',${struttura},${today},'ordinato',9);
    insert into bb_asporto_righe values (11,${asporto},1,'Focaccia',2,3,null),(12,${asporto},2,'Senza canonico',3,1,null);`);
  await assert.rejects(db.exec(`select bb_asporto_consegna('ASPORTO','[{"riga_id":999,"quantita":1}]')`), /inesistenti o duplicate/);
  const partial = await valore(`select bb_asporto_consegna('BBA:ASPORTO','[{"riga_id":11,"quantita":2},{"riga_id":12,"quantita":0}]')`);
  assert.deepEqual(partial, { esito: 'consegnato', addebitato: 4, impegnato: 9, tornano: 5, scorte_da_collegare: 0 });
  assert.equal(await valore('select count(*)::int from banco_consumi where asporto_riga_id=12'), 0);
  assert.equal((await valore("select bb_asporto_consegna('ASPORTO')")).esito, 'consegnato');
  assert.equal(await valore('select count(*)::int from bb_movimenti_wallet'), 1);

  await db.exec(`insert into bb_voucher (id,codice,struttura_id,stato,importo,supplemento,principale_id,bevanda_id,scelta,camera,servizio) values
    (${voucher},'VOUCHER',${struttura},'valido',7,0,1,2,'Colazione','2','banco'),
    (${voucherStorico},'STORICO',${struttura},'valido',7,0,null,null,'Colazione storica','3','banco');`);
  assert.equal((await valore("select bb_voucher_consuma('VOUCHER')")).scorte_da_collegare, 1);
  assert.equal((await valore("select bb_voucher_consuma('VOUCHER')")).esito, 'usato');
  assert.equal((await valore("select bb_voucher_consuma('STORICO')")).scorte_da_collegare, 1);
  assert.equal(await valore(`select pezzi from banco_consumi where voucher_id=${voucherStorico}`), null);
  assert.equal(await valore('select count(*)::int from bb_movimenti_wallet'), 3);
  await db.exec("set app.ammesso='no'; set role authenticated;");
  assert.equal(await valore('select count(*)::int from banco_consumi'), 0);
  await assert.rejects(db.exec("select ordine_stato(2,'completato')"), /accesso non consentito/);
  console.log('Collaudo banco: FIFO, rollback, coperto, conversioni, storno, asporto parziale, voucher, chiusura e permessi.');
} finally {
  await db.close();
}
