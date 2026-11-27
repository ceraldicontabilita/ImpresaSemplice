-- I due SHA-256 identificano gli originali Banco BPM. Ogni riga indica la pagina,
-- il progressivo nell'estratto, il valore precedente e la valuta letta nel PDF.
-- L'impronta verifica data contabile e importo senza esporre importi nel repository.
do $rettifica$
declare
  evidenza record;
  doc uuid;
  mov public.movimenti_banca%rowtype;
begin
  for evidenza in
    select p.*, d.sha from (values
      (2,2,21,date '2026-04-02',date '2026-04-01','06460146eb1dd07af7bb6cbc6a8fc49a'),
      (2,3,81,date '2026-04-07',date '2026-04-03','d388157405b9890ae149a8279497f8a1'),
      (2,7,211,date '2026-04-21',date '2026-04-20','3355892c0f8ee84ebefa7d228f0cef29'),
      (2,7,235,date '2026-04-24',date '2026-04-22','59a885c25bcbe0a4ac8ccd3c9738034d'),
      (2,8,257,date '2026-04-27',date '2026-04-23','99cc2f7f4bb74ef24e3e0e1d623613e2'),
      (2,8,259,date '2026-04-27',date '2026-04-24','51c5065f8ae117ef8b4e502f9f1426a7'),
      (2,8,265,date '2026-04-28',date '2026-04-27','42eba6258ccaaf82422e3f4273d73d1d'),
      (2,10,316,date '2026-05-04',date '2026-04-30','14f1e6dc0e4162f0fe210d7bed8e11e4'),
      (2,11,366,date '2026-05-07',date '2026-05-04','edce8831cfb32482c1ddc87fc0f0fbb7'),
      (2,12,429,date '2026-05-14',date '2026-05-13','e1b48bc5043173d9789c951f49975483'),
      (2,12,431,date '2026-05-14',date '2026-05-13','2f81ebf7f7bf12da5b31fdf2b086faf6'),
      (2,13,466,date '2026-05-18',date '2026-05-14','17351bdac204ae83de9df5f6c55c8c0d'),
      (2,14,497,date '2026-05-23',date '2026-05-24','5fb05868a259662ff32cb5bd6a57bc8f'),
      (2,15,527,date '2026-05-26',date '2026-05-22','4d45be064b6b5fc7bffd25f13611d70d'),
      (2,16,552,date '2026-05-29',date '2026-05-28','d167b8de1e78f0b12f77518629bac002'),
      (2,18,632,date '2026-06-04',date '2026-06-03','9a27ec8a7519addabc8e41bc6036a767'),
      (2,18,633,date '2026-06-04',date '2026-06-03','94afb840c13ee6081688b00c65350f01'),
      (2,18,636,date '2026-06-04',date '2026-06-03','e0784d7665532ecf9ef998861c5905ce'),
      (2,20,742,date '2026-06-17',date '2026-06-16','b0f91bf9b1bdb1899288de953cd7ab95'),
      (2,21,743,date '2026-06-17',date '2026-06-16','df3d948de9e17ea0f55be39a61ca8f9a'),
      (2,21,777,date '2026-06-22',date '2026-06-17','1d23ffc3168b40a0a55e47704bd0695c'),
      (2,22,794,date '2026-06-24',date '2026-06-23','511d9f57aa8595199b7de906bcdabbe5'),
      (2,22,813,date '2026-06-26',date '2026-06-22','8afeeb506f8e7bc42db22f4c507472f6'),
      (2,23,834,date '2026-06-29',date '2026-06-25','36329fbf2e0896ead002a0314a5ba57e'),
      (2,23,843,date '2026-06-30',date '2026-06-28','3d9d0d8d6f5ee06f14ac3f18cf8664b4'),
      (3,2,24,date '2026-07-02',date '2026-07-01','c18e770e51c03bb81642ea5ec4f2e757'),
      (3,2,25,date '2026-07-02',date '2026-07-01','9779e05d39aa420e81ab95ecee5dc257'),
      (3,3,63,date '2026-07-07',date '2026-07-02','37e73d58513c469ec1ac78d04fd2cebc'),
      (3,4,121,date '2026-07-13',date '2026-07-10','87b189f64757cde3492979caceb345d1'),
      (3,5,151,date '2026-07-16',date '2026-07-14','1b2bd29517daf01dffa5d72e2cde1920'),
      (3,6,183,date '2026-07-21',date '2026-07-17','2d16c30af6a00d0a12f1b61b125ccb84'),
      (3,8,274,date '2026-08-03',date '2026-07-31','70d073541ca2d0ac2c651c2c8a24fdfb'),
      (3,10,351,date '2026-08-10',date '2026-08-07','62c3c53f4960ea13d2a0932f6b2bd1bc'),
      (3,11,375,date '2026-08-14',date '2026-08-13','96bd8bf790fc2847aec1b83c84deb69d'),
      (3,11,389,date '2026-08-21',date '2026-08-14','052e1e5c7f7e84dab3151b8aa9f9900a'),
      (3,11,394,date '2026-08-24',date '2026-08-21','13ac49808ef8279987e9f9d760ca1c4d'),
      (3,12,440,date '2026-09-01',date '2026-08-31','2b6af6fac41dba08525fca3ab489ed96'),
      (3,13,470,date '2026-09-15',date '2026-09-14','92d3e93b81453f19add17f0d92b9fa45'),
      (3,13,473,date '2026-09-17',date '2026-09-16','dc2d952a0ab5d137d4a2dda58122cf47'),
      (3,13,489,date '2026-09-29',date '2026-09-26','dca58a28d4da4865667485148aca25bf'),
      (3,14,490,date '2026-09-29',date '2026-09-25','0a474bec219f5739362a1cc80786b1c0')
    ) as p(trimestre,pagina,riga,precedente,documentata,impronta)
    join (values
      (2,'2d920f4547e8d08dfad0a03c5b51fe79d3a18d48172bcb91e1e3aed31f152100'),
      (3,'a81e6c6f1c696864e752f84a6d8343f1f7bfbe6458cc352ae76bc5aaa088c52f')
    ) as d(trimestre,sha) using (trimestre)
    order by p.trimestre, p.riga
  loop
    select id into doc from public.documenti where sha256 = evidenza.sha;
    if not found then continue; end if;
    select m.* into strict mov from public.movimenti_banca m
    join public.estratti e on e.id = m.estratto_id
    where e.documento_id = doc and not e.provvisorio and e.sostituito_il is null and m.riga = evidenza.riga
    for update of m;
    if md5(to_char(mov.data_contabile, 'YYYY-MM-DD') || '|' || (mov.importo::numeric(18,2))::text) is distinct from evidenza.impronta
      or (mov.data_valuta is distinct from evidenza.precedente and mov.data_valuta is distinct from evidenza.documentata) then
      raise exception 'Rettifica BPM annullata: documento %, riga %, pagina %', doc, evidenza.riga, evidenza.pagina;
    end if;
    if mov.data_valuta is distinct from evidenza.documentata then
      update public.movimenti_banca set data_valuta = evidenza.documentata where id = mov.id;
    end if;
  end loop;
end;
$rettifica$;
