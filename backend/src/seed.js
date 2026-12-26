require('dotenv').config();
const fs = require('fs');
const path = require('path');
const bcrypt = require('bcryptjs');
const { sql, getPool } = require('./db');
const { generateToken } = require('./helpers');

function addDays(days) {
  const d = new Date();
  d.setDate(d.getDate() + days);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function copyDemoPhotos() {
  const srcDir = path.resolve(__dirname, '../../../Coba1/assets/demo');
  const dstDir = path.resolve(__dirname, '../uploads/demo');
  if (!fs.existsSync(srcDir)) return;
  fs.mkdirSync(dstDir, { recursive: true });
  for (const file of fs.readdirSync(srcDir)) {
    const src = path.join(srcDir, file);
    const dst = path.join(dstDir, file);
    if (fs.statSync(src).isFile() && !fs.existsSync(dst)) {
      fs.copyFileSync(src, dst);
    }
  }
}

async function seed({ reset = false } = {}) {
  copyDemoPhotos();
  const pool = await getPool();

  if (reset) {
    await pool.request().query(`
      DELETE FROM dbo.notifikasi;
      DELETE FROM dbo.pembawa;
      DELETE FROM dbo.barang;
      DELETE FROM dbo.anggota;
      DELETE FROM dbo.daftar;
      DELETE FROM dbo.users;
    `);
  }

  const existing = await pool
    .request()
    .input('email', sql.NVarChar(100), 'angkasa@email.com')
    .query('SELECT id_user FROM dbo.users WHERE email = @email');

  if (existing.recordset.length > 0 && !reset) {
    console.log('Data demo sudah ada di BarangKuDB. Jalankan dengan --reset untuk mengulang.');
    return;
  }

  const passHash = await bcrypt.hash('barangku123', 10);

  // 1. Insert users (sesuai proposal: Afafa & Dimas)
  const afafaRes = await pool
    .request()
    .input('nama', sql.NVarChar(50), 'Angkasa')
    .input('email', sql.NVarChar(100), 'angkasa@email.com')
    .input('hash', sql.NVarChar(255), passHash)
    .query(`
      INSERT INTO dbo.users (nama_panggilan, email, password_hash)
      OUTPUT INSERTED.id_user
      VALUES (@nama, @email, @hash)
    `);
  const afafaId = afafaRes.recordset[0].id_user;

  const dimasRes = await pool
    .request()
    .input('nama', sql.NVarChar(50), 'Dimas')
    .input('email', sql.NVarChar(100), 'dimas@students.amikom.ac.id')
    .input('hash', sql.NVarChar(255), passHash)
    .query(`
      INSERT INTO dbo.users (nama_panggilan, email, password_hash)
      OUTPUT INSERTED.id_user
      VALUES (@nama, @email, @hash)
    `);
  const dimasId = dimasRes.recordset[0].id_user;

  // 2. Daftar 1: Camping Dieng (kode x7k2p, 12 barang, 9 dikemas, 4 anggota)
  const diengRes = await pool
    .request()
    .input('judul', sql.NVarChar(100), 'Camping Dieng')
    .input('ket', sql.NVarChar(sql.MAX), 'Bawa peralatan liburan paling efisien')
    .input('berangkat', sql.Date, addDays(2))
    .input('pulang', sql.Date, addDays(4))
    .input('kode', sql.NVarChar(12), 'x7k2p')
    .query(`
      INSERT INTO dbo.daftar (judul, keterangan, tanggal_berangkat, tanggal_pulang, kode_bagikan, link_aktif)
      OUTPUT INSERTED.id_daftar
      VALUES (@judul, @ket, @berangkat, @pulang, @kode, 1)
    `);
  const diengId = diengRes.recordset[0].id_daftar;

  const tokAfafaDieng = generateToken(24);
  const tokRinaDieng = generateToken(24);
  const tokDimasDieng = generateToken(24);
  const tokJoDieng = generateToken(24);

  const diengMembers = [
    { userId: afafaId, nama: 'Angkasa', peran: 'pemilik', token: tokAfafaDieng },
    { userId: null, nama: 'Rina', peran: 'teman', token: tokRinaDieng },
    { userId: dimasId, nama: 'Dimas', peran: 'teman', token: tokDimasDieng },
    { userId: null, nama: 'Jo', peran: 'teman', token: tokJoDieng },
  ];

  for (const m of diengMembers) {
    await pool
      .request()
      .input('id_daftar', sql.Int, diengId)
      .input('id_user', sql.Int, m.userId)
      .input('nama', sql.NVarChar(50), m.nama)
      .input('peran', sql.NVarChar(10), m.peran)
      .input('token', sql.NVarChar(64), m.token)
      .query(`
        INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
        VALUES (@id_daftar, @id_user, @nama, @peran, @token)
      `);
  }

  const diengItems = [
    { nama: 'Tenda dome', jumlah: 2, kategori: 'Perlengkapan', ket: 'Kapasitas 4 orang', foto: 'demo/tenda.png', dikemas: 1, pembawa: { nama: 'Rina', token: tokRinaDieng } },
    { nama: 'Gas portable', jumlah: 2, kategori: 'Perlengkapan', ket: '2 tabung penuh', foto: 'demo/gas_portable.png', dikemas: 0, pembawa: null },
    { nama: 'Sleeping bag', jumlah: 4, kategori: 'Perlengkapan', ket: 'Untuk suhu dingin Dieng', foto: 'demo/sleeping_bag.png', dikemas: 1, pembawa: { nama: 'Angkasa', token: tokAfafaDieng } },
    { nama: 'Kompor portable', jumlah: 1, kategori: 'Perlengkapan', ket: 'Cek pemantik sebelum berangkat', foto: 'demo/kompor.png', dikemas: 1, pembawa: { nama: 'Dimas', token: tokDimasDieng } },
    { nama: 'Matras gulung', jumlah: 2, kategori: 'Perlengkapan', ket: null, foto: null, dikemas: 1, pembawa: { nama: 'Rina', token: tokRinaDieng } },
    { nama: 'Nesting set', jumlah: 1, kategori: 'Perlengkapan', ket: 'Panci + gelas lipat', foto: null, dikemas: 1, pembawa: { nama: 'Dimas', token: tokDimasDieng } },
    { nama: 'Power bank', jumlah: 1, kategori: 'Elektronik', ket: '20.000 mAh penuh', foto: 'demo/power_bank.png', dikemas: 0, pembawa: { nama: 'Angkasa', token: tokAfafaDieng } },
    { nama: 'Senter', jumlah: 1, kategori: 'Elektronik', ket: 'Pakai baterai AA', foto: 'demo/senter.png', dikemas: 0, pembawa: null },
    { nama: 'Jaket gunung', jumlah: 2, kategori: 'Pakaian', ket: 'Tahan angin & gerimis', foto: null, dikemas: 1, pembawa: { nama: 'Angkasa', token: tokAfafaDieng } },
    { nama: 'Kaos kaki tebal', jumlah: 3, kategori: 'Pakaian', ket: null, foto: null, dikemas: 1, pembawa: { nama: 'Angkasa', token: tokAfafaDieng } },
    { nama: 'Kotak P3K', jumlah: 1, kategori: 'Kesehatan', ket: 'Plester, antiseptik, obat masuk angin', foto: 'demo/p3k.png', dikemas: 1, pembawa: null },
    { nama: 'Minyak kayu putih', jumlah: 1, kategori: 'Kesehatan', ket: null, foto: null, dikemas: 1, pembawa: { nama: 'Jo', token: tokJoDieng } },
  ];

  for (const item of diengItems) {
    const r = await pool
      .request()
      .input('id_daftar', sql.Int, diengId)
      .input('nama', sql.NVarChar(100), item.nama)
      .input('jumlah', sql.Int, item.jumlah)
      .input('kategori', sql.NVarChar(30), item.kategori)
      .input('ket', sql.NVarChar(sql.MAX), item.ket)
      .input('foto', sql.NVarChar(255), item.foto)
      .input('dikemas', sql.Bit, item.dikemas)
      .query(`
        INSERT INTO dbo.barang (id_daftar, nama_barang, jumlah, kategori, keterangan, foto_barang, sudah_dikemas)
        OUTPUT INSERTED.id_barang
        VALUES (@id_daftar, @nama, @jumlah, @kategori, @ket, @foto, @dikemas)
      `);
    if (item.pembawa) {
      await pool
        .request()
        .input('id_barang', sql.Int, r.recordset[0].id_barang)
        .input('nama', sql.NVarChar(50), item.pembawa.nama)
        .input('token', sql.NVarChar(64), item.pembawa.token)
        .query(`
          INSERT INTO dbo.pembawa (id_barang, nama_pembawa, token_pembawa)
          VALUES (@id_barang, @nama, @token)
        `);
    }
  }

  // 3. Daftar 2: Pulang kampung (pribadi Afafa)
  const pulangRes = await pool
    .request()
    .input('judul', sql.NVarChar(100), 'Pulang kampung')
    .input('ket', sql.NVarChar(sql.MAX), 'Bawaan akhir pekan')
    .input('berangkat', sql.Date, addDays(9))
    .input('pulang', sql.Date, addDays(11))
    .input('kode', sql.NVarChar(12), 'p9m4q')
    .query(`
      INSERT INTO dbo.daftar (judul, keterangan, tanggal_berangkat, tanggal_pulang, kode_bagikan, link_aktif)
      OUTPUT INSERTED.id_daftar
      VALUES (@judul, @ket, @berangkat, @pulang, @kode, 1)
    `);
  const pulangId = pulangRes.recordset[0].id_daftar;
  const tokAfafaPulang = generateToken(24);
  await pool
    .request()
    .input('id_daftar', sql.Int, pulangId)
    .input('id_user', sql.Int, afafaId)
    .input('nama', sql.NVarChar(50), 'Angkasa')
    .input('peran', sql.NVarChar(10), 'pemilik')
    .input('token', sql.NVarChar(64), tokAfafaPulang)
    .query(`
      INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
      VALUES (@id_daftar, @id_user, @nama, @peran, @token)
    `);

  const pulangItems = [
    { nama: 'Baju ganti', jumlah: 3, kategori: 'Pakaian', dikemas: 1 },
    { nama: 'Charger HP', jumlah: 1, kategori: 'Elektronik', dikemas: 0 },
    { nama: 'Oleh-oleh bakpia', jumlah: 2, kategori: 'Perlengkapan', dikemas: 0 },
  ];
  for (const item of pulangItems) {
    await pool
      .request()
      .input('id_daftar', sql.Int, pulangId)
      .input('nama', sql.NVarChar(100), item.nama)
      .input('jumlah', sql.Int, item.jumlah)
      .input('kategori', sql.NVarChar(30), item.kategori)
      .input('dikemas', sql.Bit, item.dikemas)
      .query(`
        INSERT INTO dbo.barang (id_daftar, nama_barang, jumlah, kategori, sudah_dikemas)
        VALUES (@id_daftar, @nama, @jumlah, @kategori, @dikemas)
      `);
  }

  // 4. Daftar 3: Futsal Jumat (pemilik Dimas, Afafa diajak teman & bawa 1 barang)
  const futsalRes = await pool
    .request()
    .input('judul', sql.NVarChar(100), 'Futsal Jumat')
    .input('ket', sql.NVarChar(sql.MAX), 'Lapangan Jakal jam 19.00')
    .input('berangkat', sql.Date, addDays(5))
    .input('kode', sql.NVarChar(12), 'f5t8z')
    .query(`
      INSERT INTO dbo.daftar (judul, keterangan, tanggal_berangkat, kode_bagikan, link_aktif)
      OUTPUT INSERTED.id_daftar
      VALUES (@judul, @ket, @berangkat, @kode, 1)
    `);
  const futsalId = futsalRes.recordset[0].id_daftar;
  const tokDimasFutsal = generateToken(24);
  const tokAfafaFutsal = generateToken(24);

  await pool
    .request()
    .input('id_daftar', sql.Int, futsalId)
    .input('id_user', sql.Int, dimasId)
    .input('nama', sql.NVarChar(50), 'Dimas')
    .input('peran', sql.NVarChar(10), 'pemilik')
    .input('token', sql.NVarChar(64), tokDimasFutsal)
    .query(`
      INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
      VALUES (@id_daftar, @id_user, @nama, @peran, @token)
    `);
  await pool
    .request()
    .input('id_daftar', sql.Int, futsalId)
    .input('id_user', sql.Int, afafaId)
    .input('nama', sql.NVarChar(50), 'Angkasa')
    .input('peran', sql.NVarChar(10), 'teman')
    .input('token', sql.NVarChar(64), tokAfafaFutsal)
    .query(`
      INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
      VALUES (@id_daftar, @id_user, @nama, @peran, @token)
    `);

  const futsalItems = [
    { nama: 'Bola futsal', jumlah: 1, kategori: 'Perlengkapan', pembawa: { nama: 'Dimas', token: tokDimasFutsal } },
    { nama: 'Rompi tim', jumlah: 6, kategori: 'Pakaian', pembawa: { nama: 'Angkasa', token: tokAfafaFutsal } },
    { nama: 'Air mineral galon mini', jumlah: 2, kategori: 'Perlengkapan', pembawa: null },
    { nama: 'Plester & spray dingin', jumlah: 1, kategori: 'Kesehatan', pembawa: null },
    { nama: 'Pompa bola', jumlah: 1, kategori: 'Perlengkapan', pembawa: { nama: 'Dimas', token: tokDimasFutsal } },
  ];
  for (const item of futsalItems) {
    const r = await pool
      .request()
      .input('id_daftar', sql.Int, futsalId)
      .input('nama', sql.NVarChar(100), item.nama)
      .input('jumlah', sql.Int, item.jumlah)
      .input('kategori', sql.NVarChar(30), item.kategori)
      .query(`
        INSERT INTO dbo.barang (id_daftar, nama_barang, jumlah, kategori, sudah_dikemas)
        OUTPUT INSERTED.id_barang
        VALUES (@id_daftar, @nama, @jumlah, @kategori, 0)
      `);
    if (item.pembawa) {
      await pool
        .request()
        .input('id_barang', sql.Int, r.recordset[0].id_barang)
        .input('nama', sql.NVarChar(50), item.pembawa.nama)
        .input('token', sql.NVarChar(64), item.pembawa.token)
        .query(`
          INSERT INTO dbo.pembawa (id_barang, nama_pembawa, token_pembawa)
          VALUES (@id_barang, @nama, @token)
        `);
    }
  }

  // 5. Daftar 4 (Arsip / Template): Trip Pantai Gunungkidul
  const pantaiRes = await pool
    .request()
    .input('judul', sql.NVarChar(100), 'Trip Pantai Gunungkidul')
    .input('ket', sql.NVarChar(sql.MAX), 'Template bawaan main ke pantai 2 hari 1 malam')
    .input('berangkat', sql.Date, addDays(-14))
    .input('pulang', sql.Date, addDays(-13))
    .input('kode', sql.NVarChar(12), 'g7k3m')
    .query(`
      INSERT INTO dbo.daftar (judul, keterangan, tanggal_berangkat, tanggal_pulang, kode_bagikan, link_aktif, diarsipkan)
      OUTPUT INSERTED.id_daftar
      VALUES (@judul, @ket, @berangkat, @pulang, @kode, 0, 1)
    `);
  const pantaiId = pantaiRes.recordset[0].id_daftar;
  await pool
    .request()
    .input('id_daftar', sql.Int, pantaiId)
    .input('id_user', sql.Int, afafaId)
    .input('nama', sql.NVarChar(50), 'Angkasa')
    .input('peran', sql.NVarChar(10), 'pemilik')
    .input('token', sql.NVarChar(64), generateToken(24))
    .query(`
      INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
      VALUES (@id_daftar, @id_user, @nama, @peran, @token)
    `);

  const pantaiItems = [
    { nama: 'Sunblock SPF 50', jumlah: 1, kategori: 'Kesehatan', foto: null },
    { nama: 'Baju renang & ganti', jumlah: 3, kategori: 'Pakaian', foto: null },
    { nama: 'Handuk microfiber', jumlah: 1, kategori: 'Perlengkapan', foto: null },
    { nama: 'Sandal jepit', jumlah: 1, kategori: 'Pakaian', foto: null },
    { nama: 'Dry bag tahan air', jumlah: 1, kategori: 'Perlengkapan', foto: null },
    { nama: 'Power bank', jumlah: 1, kategori: 'Elektronik', foto: 'demo/power_bank.png' },
  ];
  for (const item of pantaiItems) {
    await pool
      .request()
      .input('id_daftar', sql.Int, pantaiId)
      .input('nama', sql.NVarChar(100), item.nama)
      .input('jumlah', sql.Int, item.jumlah)
      .input('kategori', sql.NVarChar(30), item.kategori)
      .input('foto', sql.NVarChar(255), item.foto)
      .query(`
        INSERT INTO dbo.barang (id_daftar, nama_barang, jumlah, kategori, foto_barang, sudah_dikemas, sudah_dikemas_pulang)
        VALUES (@id_daftar, @nama, @jumlah, @kategori, @foto, 1, 1)
      `);
  }

  // 6. Notifikasi awal untuk Angkasa
  const initialNotifs = [
    {
      daftarId: diengId,
      judul: 'Camping Dieng berangkat 2 hari lagi!',
      pesan: 'Masih ada 3 barang yang belum masuk tas dan 3 barang belum ada pembawanya.',
      tipe: 'pengingat',
    },
    {
      daftarId: diengId,
      judul: 'Rina & Dimas sudah memilih barang',
      pesan: 'Tenda dome dibawa Rina, Kompor portable dibawa Dimas.',
      tipe: 'grup',
    },
    {
      daftarId: pantaiId,
      judul: 'Template perjalanan siap dipakai',
      pesan: 'Arsip "Trip Pantai Gunungkidul" berisi 6 barang siap dijadikan daftar baru.',
      tipe: 'arsip',
    },
  ];
  for (const n of initialNotifs) {
    await pool
      .request()
      .input('id_user', sql.Int, afafaId)
      .input('id_daftar', sql.Int, n.daftarId)
      .input('judul', sql.NVarChar(120), n.judul)
      .input('pesan', sql.NVarChar(300), n.pesan)
      .input('tipe', sql.NVarChar(20), n.tipe)
      .query(`
        INSERT INTO dbo.notifikasi (id_user, id_daftar, judul, pesan, tipe)
        VALUES (@id_user, @id_daftar, @judul, @pesan, @tipe)
      `);
  }

  console.log('Seed data demo BarangKuDB berhasil! Akun: angkasa@email.com / barangku123');
}

if (require.main === module) {
  const reset = process.argv.includes('--reset');
  seed({ reset })
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('Seed gagal:', err);
      process.exit(1);
    });
}

module.exports = { seed };
