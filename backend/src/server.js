require('dotenv').config();
const express = require('express');
const cors = require('cors');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFile } = require('child_process');
const bcrypt = require('bcryptjs');
const multer = require('multer');

const { sql, getPool } = require('./db');
const {
  generateToken,
  generateShareCode,
  formatDateOnly,
  formatIso,
  normalizeEmail,
  escapeHtml,
} = require('./helpers');

const app = express();
const PORT = Number(process.env.PORT || 3000);

const uploadsDir = path.resolve(__dirname, '../uploads');
fs.mkdirSync(uploadsDir, { recursive: true });

app.use(cors());
app.use(express.json({ limit: '5mb' }));
app.use(express.urlencoded({ extended: true }));
app.use('/uploads', express.static(uploadsDir));

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, uploadsDir),
  filename: (_req, file, cb) => {
    const ext = path.extname(file.originalname || '.jpg').toLowerCase() || '.jpg';
    const safeExt = ['.jpg', '.jpeg', '.png', '.webp'].includes(ext) ? ext : '.jpg';
    cb(null, `item_${Date.now()}_${generateToken(6)}${safeExt}`);
  },
});

const upload = multer({
  storage,
  limits: { fileSize: 5 * 1024 * 1024 },
});

// ---------------- Auth Helpers ----------------

function extractBearerToken(req) {
  const header = req.headers.authorization || '';
  if (header.toLowerCase().startsWith('bearer ')) {
    return header.slice(7).trim();
  }
  return null;
}

async function resolveActor(req) {
  const token = extractBearerToken(req);
  if (!token) return { user: null, guestMember: null, token: null };

  const pool = await getPool();
  const userRes = await pool
    .request()
    .input('token', sql.NVarChar(64), token)
    .query(`
      SELECT id_user, nama_panggilan, email, foto_profil, tanggal_dibuat
      FROM dbo.users
      WHERE token_sesi = @token
    `);

  if (userRes.recordset.length > 0) {
    return { user: userRes.recordset[0], guestMember: null, token };
  }

  const memberRes = await pool
    .request()
    .input('token', sql.NVarChar(64), token)
    .query(`
      SELECT id_anggota, id_daftar, id_user, nama_tampil, peran, token_akses, tanggal_bergabung
      FROM dbo.anggota
      WHERE token_akses = @token
    `);

  if (memberRes.recordset.length > 0) {
    return { user: null, guestMember: memberRes.recordset[0], token };
  }

  return { user: null, guestMember: null, token };
}

async function requireUser(req, res, next) {
  try {
    const actor = await resolveActor(req);
    if (!actor.user) {
      return res.status(401).json({ error: 'Sesi login tidak valid. Silakan masuk kembali.' });
    }
    req.user = actor.user;
    req.authToken = actor.token;
    next();
  } catch (err) {
    next(err);
  }
}

async function getMemberForDaftar(pool, daftarId, actor) {
  if (actor.user) {
    const res = await pool
      .request()
      .input('id_daftar', sql.Int, daftarId)
      .input('id_user', sql.Int, actor.user.id_user)
      .query(`
        SELECT id_anggota, id_daftar, id_user, nama_tampil, peran, token_akses, tanggal_bergabung
        FROM dbo.anggota
        WHERE id_daftar = @id_daftar AND id_user = @id_user
      `);
    return res.recordset[0] || null;
  }
  if (actor.guestMember && actor.guestMember.id_daftar === daftarId) {
    return actor.guestMember;
  }
  return null;
}

// ---------------- Serialization Helpers ----------------

function serializeUser(row) {
  return {
    id: row.id_user,
    nama: row.nama_panggilan,
    email: row.email,
    fotoProfil: row.foto_profil || null,
    dibuat: formatIso(row.tanggal_dibuat),
  };
}

function serializeAnggota(row) {
  return {
    id: row.id_anggota,
    daftarId: row.id_daftar,
    userId: row.id_user ?? null,
    namaTampil: row.nama_tampil,
    peran: row.peran,
    tokenAkses: row.token_akses,
    bergabung: formatIso(row.tanggal_bergabung),
  };
}

function serializeBarang(row) {
  return {
    id: row.id_barang,
    daftarId: row.id_daftar,
    nama: row.nama_barang,
    jumlah: row.jumlah,
    kategori: row.kategori,
    keterangan: row.keterangan || null,
    foto: row.foto_barang || null,
    sudahDikemas: Boolean(row.sudah_dikemas),
    sudahDikemasPulang: Boolean(row.sudah_dikemas_pulang),
    diubah: formatIso(row.tanggal_diubah),
    pembawa: row.nama_pembawa
      ? {
          nama: row.nama_pembawa,
          token: row.token_pembawa,
          dipilih: formatIso(row.tanggal_dipilih),
        }
      : null,
  };
}

async function hydrateDaftarByIds(pool, daftarIds) {
  if (!daftarIds.length) return [];
  const idList = daftarIds.map((n) => Number(n)).filter(Number.isInteger);
  if (!idList.length) return [];

  const inClause = idList.join(',');

  // Jalankan berurutan (sangat cepat & mencegah deadlock/timeout pada driver ODBC msnodesqlv8)
  const daftarRes = await pool.request().query(`
    SELECT id_daftar, judul, keterangan, tanggal_berangkat, tanggal_pulang,
           kode_bagikan, link_aktif, diarsipkan, foto_perjalanan, tanggal_dibuat
    FROM dbo.daftar
    WHERE id_daftar IN (${inClause})
  `);

  const anggotaRes = await pool.request().query(`
    SELECT id_anggota, id_daftar, id_user, nama_tampil, peran, token_akses, tanggal_bergabung
    FROM dbo.anggota
    WHERE id_daftar IN (${inClause})
    ORDER BY CASE WHEN peran = N'pemilik' THEN 0 ELSE 1 END, tanggal_bergabung ASC
  `);

  const barangRes = await pool.request().query(`
    SELECT b.id_barang, b.id_daftar, b.nama_barang, b.jumlah, b.kategori,
           b.keterangan, b.foto_barang, b.sudah_dikemas, b.sudah_dikemas_pulang, b.tanggal_diubah,
           p.nama_pembawa, p.token_pembawa, p.tanggal_dipilih
    FROM dbo.barang b
    LEFT JOIN dbo.pembawa p ON p.id_barang = b.id_barang
    WHERE b.id_daftar IN (${inClause})
    ORDER BY b.id_barang ASC
  `);

  const anggotaByDaftar = new Map();
  for (const row of anggotaRes.recordset) {
    const arr = anggotaByDaftar.get(row.id_daftar) || [];
    arr.push(serializeAnggota(row));
    anggotaByDaftar.set(row.id_daftar, arr);
  }

  const barangByDaftar = new Map();
  for (const row of barangRes.recordset) {
    const arr = barangByDaftar.get(row.id_daftar) || [];
    arr.push(serializeBarang(row));
    barangByDaftar.set(row.id_daftar, arr);
  }

  const mapById = new Map();
  for (const row of daftarRes.recordset) {
    mapById.set(row.id_daftar, {
      id: row.id_daftar,
      judul: row.judul,
      keterangan: row.keterangan || null,
      tanggalBerangkat: formatDateOnly(row.tanggal_berangkat),
      tanggalPulang: formatDateOnly(row.tanggal_pulang),
      kodeBagikan: row.kode_bagikan,
      linkAktif: Boolean(row.link_aktif),
      diarsipkan: Boolean(row.diarsipkan),
      fotoPerjalanan: row.foto_perjalanan || null,
      dibuat: formatIso(row.tanggal_dibuat),
      anggota: anggotaByDaftar.get(row.id_daftar) || [],
      barang: barangByDaftar.get(row.id_daftar) || [],
    });
  }

  return idList.map((id) => mapById.get(id)).filter(Boolean);
}

function serializeNotifikasi(row) {
  return {
    id: row.id_notifikasi,
    userId: row.id_user,
    daftarId: row.id_daftar ?? null,
    judul: row.judul,
    pesan: row.pesan,
    tipe: row.tipe || 'info',
    sudahDibaca: Boolean(row.sudah_dibaca),
    dibuat: formatIso(row.tanggal_dibuat),
  };
}

async function createNotification(pool, { userId, daftarId = null, judul, pesan, tipe = 'info' }) {
  if (!userId) return;
  await pool
    .request()
    .input('id_user', sql.Int, userId)
    .input('id_daftar', sql.Int, daftarId)
    .input('judul', sql.NVarChar(120), judul)
    .input('pesan', sql.NVarChar(300), pesan)
    .input('tipe', sql.NVarChar(20), tipe)
    .query(`
      INSERT INTO dbo.notifikasi (id_user, id_daftar, judul, pesan, tipe)
      VALUES (@id_user, @id_daftar, @judul, @pesan, @tipe)
    `);
}

// ---------------- Health ----------------

app.get('/api/health', async (_req, res, next) => {
  try {
    const pool = await getPool();
    const r = await pool.request().query('SELECT DB_NAME() AS db, SYSDATETIME() AS serverTime');
    res.json({ ok: true, database: r.recordset[0].db, serverTime: r.recordset[0].serverTime });
  } catch (err) {
    next(err);
  }
});

// ---------------- Auth ----------------

app.post('/api/auth/register', async (req, res, next) => {
  try {
    const nama = String(req.body.nama || req.body.nama_panggilan || '').trim();
    const email = normalizeEmail(req.body.email);
    const password = String(req.body.password || '');

    if (!nama) return res.status(400).json({ error: 'Nama panggilan wajib diisi.' });
    if (!email || !email.includes('@')) return res.status(400).json({ error: 'Format email tidak valid.' });
    if (password.length < 8) return res.status(400).json({ error: 'Kata sandi minimal 8 karakter.' });

    const pool = await getPool();
    const dup = await pool
      .request()
      .input('email', sql.NVarChar(100), email)
      .query('SELECT id_user FROM dbo.users WHERE email = @email');

    if (dup.recordset.length > 0) {
      return res.status(409).json({ error: 'Email sudah terdaftar.' });
    }

    const hash = await bcrypt.hash(password, 10);
    const token = generateToken(32);

    const inserted = await pool
      .request()
      .input('nama', sql.NVarChar(50), nama)
      .input('email', sql.NVarChar(100), email)
      .input('hash', sql.NVarChar(255), hash)
      .input('token', sql.NVarChar(64), token)
      .query(`
        INSERT INTO dbo.users (nama_panggilan, email, password_hash, token_sesi)
        OUTPUT INSERTED.id_user, INSERTED.nama_panggilan, INSERTED.email, INSERTED.foto_profil, INSERTED.tanggal_dibuat
        VALUES (@nama, @email, @hash, @token)
      `);

    res.status(201).json({
      token,
      user: serializeUser(inserted.recordset[0]),
    });
  } catch (err) {
    next(err);
  }
});

app.post('/api/auth/login', async (req, res, next) => {
  try {
    const email = normalizeEmail(req.body.email);
    const password = String(req.body.password || '');

    if (!email || !password) {
      return res.status(400).json({ error: 'Email dan kata sandi wajib diisi.' });
    }

    const pool = await getPool();
    const found = await pool
      .request()
      .input('email', sql.NVarChar(100), email)
      .query(`
        SELECT id_user, nama_panggilan, email, password_hash, foto_profil, tanggal_dibuat
        FROM dbo.users
        WHERE email = @email
      `);

    if (found.recordset.length === 0) {
      return res.status(401).json({ error: 'Email atau kata sandi salah.' });
    }

    const userRow = found.recordset[0];
    const valid = await bcrypt.compare(password, userRow.password_hash);
    if (!valid) {
      return res.status(401).json({ error: 'Email atau kata sandi salah.' });
    }

    const token = generateToken(32);
    await pool
      .request()
      .input('token', sql.NVarChar(64), token)
      .input('id', sql.Int, userRow.id_user)
      .query('UPDATE dbo.users SET token_sesi = @token WHERE id_user = @id');

    res.json({
      token,
      user: serializeUser(userRow),
    });
  } catch (err) {
    next(err);
  }
});

app.post('/api/auth/logout', requireUser, async (req, res, next) => {
  try {
    const pool = await getPool();
    await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .query('UPDATE dbo.users SET token_sesi = NULL WHERE id_user = @id');
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

// ---------------- Profile ----------------

app.get('/api/profile', requireUser, async (req, res, next) => {
  try {
    const pool = await getPool();
    const statsRes = await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .query(`
        SELECT
          SUM(CASE WHEN a.peran = N'pemilik' THEN 1 ELSE 0 END) AS daftarKamu,
          SUM(CASE WHEN a.peran = N'teman' THEN 1 ELSE 0 END) AS diajakTeman,
          (
            SELECT COUNT(*)
            FROM dbo.pembawa p
            INNER JOIN dbo.anggota a2 ON a2.token_akses = p.token_pembawa
            WHERE a2.id_user = @id_user
          ) AS kamuBawa
        FROM dbo.anggota a
        WHERE a.id_user = @id_user
      `);

    const s = statsRes.recordset[0] || {};
    res.json({
      user: serializeUser(req.user),
      stats: {
        daftarKamu: Number(s.daftarKamu || 0),
        diajakTeman: Number(s.diajakTeman || 0),
        kamuBawa: Number(s.kamuBawa || 0),
      },
    });
  } catch (err) {
    next(err);
  }
});

app.put('/api/profile', requireUser, async (req, res, next) => {
  try {
    const nama = String(req.body.nama || req.body.nama_panggilan || req.user.nama_panggilan).trim();
    const email = normalizeEmail(req.body.email || req.user.email);

    if (!nama) return res.status(400).json({ error: 'Nama panggilan tidak boleh kosong.' });
    if (!email || !email.includes('@')) return res.status(400).json({ error: 'Format email tidak valid.' });

    const pool = await getPool();
    const dup = await pool
      .request()
      .input('email', sql.NVarChar(100), email)
      .input('id', sql.Int, req.user.id_user)
      .query('SELECT id_user FROM dbo.users WHERE email = @email AND id_user <> @id');

    if (dup.recordset.length > 0) {
      return res.status(409).json({ error: 'Email sudah dipakai akun lain.' });
    }

    const updated = await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .input('nama', sql.NVarChar(50), nama)
      .input('email', sql.NVarChar(100), email)
      .query(`
        UPDATE dbo.users
        SET nama_panggilan = @nama, email = @email
        OUTPUT INSERTED.id_user, INSERTED.nama_panggilan, INSERTED.email, INSERTED.foto_profil, INSERTED.tanggal_dibuat
        WHERE id_user = @id
      `);

    // Sinkronkan nama tampil di anggota & pembawa
    await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .input('nama', sql.NVarChar(50), nama)
      .query(`
        UPDATE dbo.anggota SET nama_tampil = @nama WHERE id_user = @id;
        UPDATE p
        SET p.nama_pembawa = @nama
        FROM dbo.pembawa p
        INNER JOIN dbo.anggota a ON a.token_akses = p.token_pembawa
        WHERE a.id_user = @id;
      `);

    res.json({ user: serializeUser(updated.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

app.put('/api/profile/password', requireUser, async (req, res, next) => {
  try {
    const oldPassword = String(req.body.oldPassword || '');
    const newPassword = String(req.body.newPassword || '');

    if (newPassword.length < 8) {
      return res.status(400).json({ error: 'Kata sandi baru minimal 8 karakter.' });
    }

    const pool = await getPool();
    const r = await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .query('SELECT password_hash FROM dbo.users WHERE id_user = @id');

    const ok = await bcrypt.compare(oldPassword, r.recordset[0].password_hash);
    if (!ok) {
      return res.status(400).json({ error: 'Kata sandi lama tidak cocok.' });
    }

    const newHash = await bcrypt.hash(newPassword, 10);
    await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .input('hash', sql.NVarChar(255), newHash)
      .query('UPDATE dbo.users SET password_hash = @hash WHERE id_user = @id');

    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

app.post('/api/profile/foto', requireUser, upload.single('foto'), async (req, res, next) => {
  try {
    if (!req.file) {
      return res.status(400).json({ error: 'File foto profil wajib diunggah.' });
    }
    const pool = await getPool();
    const updated = await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .input('foto', sql.NVarChar(255), req.file.filename)
      .query(`
        UPDATE dbo.users
        SET foto_profil = @foto
        OUTPUT INSERTED.id_user, INSERTED.nama_panggilan, INSERTED.email, INSERTED.foto_profil, INSERTED.tanggal_dibuat
        WHERE id_user = @id
      `);
    res.json({ user: serializeUser(updated.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

app.delete('/api/profile/foto', requireUser, async (req, res, next) => {
  try {
    const pool = await getPool();
    const updated = await pool
      .request()
      .input('id', sql.Int, req.user.id_user)
      .query(`
        UPDATE dbo.users
        SET foto_profil = NULL
        OUTPUT INSERTED.id_user, INSERTED.nama_panggilan, INSERTED.email, INSERTED.foto_profil, INSERTED.tanggal_dibuat
        WHERE id_user = @id
      `);
    res.json({ user: serializeUser(updated.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

// ---------------- Home Bundle (1 request untuk Beranda) ----------------

app.get('/api/home', requireUser, async (req, res, next) => {
  try {
    const pool = await getPool();

    const statsRes = await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .query(`
        SELECT
          SUM(CASE WHEN a.peran = N'pemilik' THEN 1 ELSE 0 END) AS daftarKamu,
          SUM(CASE WHEN a.peran = N'teman' THEN 1 ELSE 0 END) AS diajakTeman,
          (
            SELECT COUNT(*)
            FROM dbo.pembawa p
            INNER JOIN dbo.anggota a2 ON a2.token_akses = p.token_pembawa
            WHERE a2.id_user = @id_user
          ) AS kamuBawa
        FROM dbo.anggota a
        WHERE a.id_user = @id_user
      `);
    const s = statsRes.recordset[0] || {};

    const idsRes = await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .query(`
        SELECT d.id_daftar, d.diarsipkan
        FROM dbo.daftar d
        INNER JOIN dbo.anggota a ON a.id_daftar = d.id_daftar
        WHERE a.id_user = @id_user
        ORDER BY
          CASE WHEN d.tanggal_berangkat IS NULL THEN 1 ELSE 0 END,
          d.tanggal_berangkat ASC,
          d.tanggal_dibuat DESC
      `);

    const allIds = idsRes.recordset.map((r) => r.id_daftar);
    const hydrated = await hydrateDaftarByIds(pool, allIds);
    const activeDaftar = hydrated.filter((d) => !d.diarsipkan);
    const archivedDaftar = hydrated.filter((d) => d.diarsipkan);

    const notifRes = await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .query(`
        SELECT TOP 50 id_notifikasi, id_user, id_daftar, judul, pesan, tipe, sudah_dibaca, tanggal_dibuat
        FROM dbo.notifikasi
        WHERE id_user = @id_user
        ORDER BY tanggal_dibuat DESC, id_notifikasi DESC
      `);
    const notifikasi = notifRes.recordset.map(serializeNotifikasi);
    const unreadCount = notifikasi.filter((n) => !n.sudahDibaca).length;

    res.json({
      user: serializeUser(req.user),
      stats: {
        daftarKamu: Number(s.daftarKamu || 0),
        diajakTeman: Number(s.diajakTeman || 0),
        kamuBawa: Number(s.kamuBawa || 0),
      },
      daftar: activeDaftar,
      archived: archivedDaftar,
      notifikasi,
      unreadCount,
    });
  } catch (err) {
    next(err);
  }
});

// ---------------- Daftar ----------------

app.get('/api/daftar', requireUser, async (req, res, next) => {
  try {
    const archivedOnly = req.query.archived === 'true' || req.query.archived === '1';
    const pool = await getPool();
    const idsRes = await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .input('diarsipkan', sql.Bit, archivedOnly ? 1 : 0)
      .query(`
        SELECT d.id_daftar
        FROM dbo.daftar d
        INNER JOIN dbo.anggota a ON a.id_daftar = d.id_daftar
        WHERE a.id_user = @id_user AND d.diarsipkan = @diarsipkan
        ORDER BY
          CASE WHEN d.tanggal_berangkat IS NULL THEN 1 ELSE 0 END,
          d.tanggal_berangkat ASC,
          d.tanggal_dibuat DESC
      `);

    const ids = idsRes.recordset.map((r) => r.id_daftar);
    const items = await hydrateDaftarByIds(pool, ids);
    res.json({ daftar: items });
  } catch (err) {
    next(err);
  }
});

app.post('/api/daftar', requireUser, upload.single('foto'), async (req, res, next) => {
  try {
    const judul = String(req.body.judul || '').trim();
    const keterangan = req.body.keterangan ? String(req.body.keterangan).trim() : null;
    const tanggalBerangkat = req.body.tanggalBerangkat || null;
    const tanggalPulang = req.body.tanggalPulang || null;
    const fotoPerjalanan = req.file ? req.file.filename : (req.body.fotoPerjalanan || null);

    if (!judul) return res.status(400).json({ error: 'Nama daftar wajib diisi.' });

    const pool = await getPool();
    let kode = generateShareCode(5);
    for (let i = 0; i < 5; i++) {
      const exists = await pool
        .request()
        .input('kode', sql.NVarChar(12), kode)
        .query('SELECT id_daftar FROM dbo.daftar WHERE kode_bagikan = @kode');
      if (exists.recordset.length === 0) break;
      kode = generateShareCode(6);
    }

    const daftarRes = await pool
      .request()
      .input('judul', sql.NVarChar(100), judul)
      .input('ket', sql.NVarChar(sql.MAX), keterangan)
      .input('berangkat', sql.Date, tanggalBerangkat)
      .input('pulang', sql.Date, tanggalPulang)
      .input('kode', sql.NVarChar(12), kode)
      .input('foto', sql.NVarChar(255), fotoPerjalanan)
      .query(`
        INSERT INTO dbo.daftar (judul, keterangan, tanggal_berangkat, tanggal_pulang, kode_bagikan, link_aktif, foto_perjalanan)
        OUTPUT INSERTED.id_daftar
        VALUES (@judul, @ket, @berangkat, @pulang, @kode, 1, @foto)
      `);

    const daftarId = daftarRes.recordset[0].id_daftar;
    const tokenAkses = generateToken(24);

    await pool
      .request()
      .input('id_daftar', sql.Int, daftarId)
      .input('id_user', sql.Int, req.user.id_user)
      .input('nama', sql.NVarChar(50), req.user.nama_panggilan)
      .input('token', sql.NVarChar(64), tokenAkses)
      .query(`
        INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
        VALUES (@id_daftar, @id_user, @nama, N'pemilik', @token)
      `);

    const [created] = await hydrateDaftarByIds(pool, [daftarId]);
    res.status(201).json({ daftar: created });
  } catch (err) {
    next(err);
  }
});

app.get('/api/daftar/:id', async (req, res, next) => {
  try {
    const daftarId = Number(req.params.id);
    if (!Number.isInteger(daftarId)) return res.status(400).json({ error: 'ID daftar tidak valid.' });

    const actor = await resolveActor(req);
    const pool = await getPool();
    const member = await getMemberForDaftar(pool, daftarId, actor);
    if (!member) {
      return res.status(403).json({ error: 'Kamu belum menjadi anggota daftar ini.' });
    }

    const [daftar] = await hydrateDaftarByIds(pool, [daftarId]);
    if (!daftar) return res.status(404).json({ error: 'Daftar tidak ditemukan.' });

    res.json({ daftar, me: serializeAnggota(member) });
  } catch (err) {
    next(err);
  }
});

app.put('/api/daftar/:id', requireUser, upload.single('foto'), async (req, res, next) => {
  try {
    const daftarId = Number(req.params.id);
    if (!Number.isInteger(daftarId)) return res.status(400).json({ error: 'ID daftar tidak valid.' });

    const pool = await getPool();
    const member = await getMemberForDaftar(pool, daftarId, { user: req.user, guestMember: null });
    if (!member || member.peran !== 'pemilik') {
      return res.status(403).json({ error: 'Hanya pemilik daftar yang dapat mengubah daftar ini.' });
    }

    const currentRes = await pool
      .request()
      .input('id', sql.Int, daftarId)
      .query('SELECT * FROM dbo.daftar WHERE id_daftar = @id');
    if (currentRes.recordset.length === 0) {
      return res.status(404).json({ error: 'Daftar tidak ditemukan.' });
    }
    const cur = currentRes.recordset[0];

    const judul = req.body.judul !== undefined ? String(req.body.judul).trim() : cur.judul;
    if (!judul) return res.status(400).json({ error: 'Nama daftar tidak boleh kosong.' });

    const keterangan = req.body.keterangan !== undefined
      ? (req.body.keterangan ? String(req.body.keterangan).trim() : null)
      : cur.keterangan;
    const tanggalBerangkat = req.body.tanggalBerangkat !== undefined
      ? (req.body.tanggalBerangkat || null)
      : formatDateOnly(cur.tanggal_berangkat);
    const tanggalPulang = req.body.tanggalPulang !== undefined
      ? (req.body.tanggalPulang || null)
      : formatDateOnly(cur.tanggal_pulang);
    const linkAktif = req.body.linkAktif !== undefined
      ? (req.body.linkAktif === true || req.body.linkAktif === 'true')
      : Boolean(cur.link_aktif);

    let fotoPerjalanan = cur.foto_perjalanan;
    if (req.file) {
      fotoPerjalanan = req.file.filename;
    } else if (req.body.hapusFoto === 'true' || req.body.hapusFoto === true) {
      fotoPerjalanan = null;
    }

    await pool
      .request()
      .input('id', sql.Int, daftarId)
      .input('judul', sql.NVarChar(100), judul)
      .input('ket', sql.NVarChar(sql.MAX), keterangan)
      .input('berangkat', sql.Date, tanggalBerangkat)
      .input('pulang', sql.Date, tanggalPulang)
      .input('aktif', sql.Bit, linkAktif ? 1 : 0)
      .input('foto', sql.NVarChar(255), fotoPerjalanan)
      .query(`
        UPDATE dbo.daftar
        SET judul = @judul,
            keterangan = @ket,
            tanggal_berangkat = @berangkat,
            tanggal_pulang = @pulang,
            link_aktif = @aktif,
            foto_perjalanan = @foto
        WHERE id_daftar = @id
      `);

    const [updated] = await hydrateDaftarByIds(pool, [daftarId]);
    res.json({ daftar: updated });
  } catch (err) {
    next(err);
  }
});

app.delete('/api/daftar/:id', requireUser, async (req, res, next) => {
  try {
    const daftarId = Number(req.params.id);
    if (!Number.isInteger(daftarId)) return res.status(400).json({ error: 'ID daftar tidak valid.' });

    const pool = await getPool();
    const member = await getMemberForDaftar(pool, daftarId, { user: req.user, guestMember: null });
    if (!member || member.peran !== 'pemilik') {
      return res.status(403).json({ error: 'Hanya pemilik daftar yang dapat menghapus daftar ini.' });
    }

    await pool.request().input('id', sql.Int, daftarId).query('DELETE FROM dbo.daftar WHERE id_daftar = @id');
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

// Arsipkan / Kembalikan daftar perjalanan
app.patch('/api/daftar/:id/arsip', requireUser, async (req, res, next) => {
  try {
    const daftarId = Number(req.params.id);
    if (!Number.isInteger(daftarId)) return res.status(400).json({ error: 'ID daftar tidak valid.' });

    const pool = await getPool();
    const member = await getMemberForDaftar(pool, daftarId, { user: req.user, guestMember: null });
    if (!member || member.peran !== 'pemilik') {
      return res.status(403).json({ error: 'Hanya pemilik daftar yang dapat mengarsipkan daftar ini.' });
    }

    const curRes = await pool
      .request()
      .input('id', sql.Int, daftarId)
      .query('SELECT judul, diarsipkan FROM dbo.daftar WHERE id_daftar = @id');
    if (curRes.recordset.length === 0) {
      return res.status(404).json({ error: 'Daftar tidak ditemukan.' });
    }
    const cur = curRes.recordset[0];
    const nextVal = req.body.diarsipkan !== undefined ? Boolean(req.body.diarsipkan) : !Boolean(cur.diarsipkan);

    await pool
      .request()
      .input('id', sql.Int, daftarId)
      .input('val', sql.Bit, nextVal ? 1 : 0)
      .query('UPDATE dbo.daftar SET diarsipkan = @val WHERE id_daftar = @id');

    if (nextVal) {
      await createNotification(pool, {
        userId: req.user.id_user,
        daftarId,
        judul: 'Tersimpan di Arsip & Template',
        pesan: `"${cur.judul}" disimpan ke arsip dan bisa dipakai lagi kapan saja sebagai template.`,
        tipe: 'arsip',
      });
    }

    const [updated] = await hydrateDaftarByIds(pool, [daftarId]);
    res.json({ daftar: updated });
  } catch (err) {
    next(err);
  }
});

// Gunakan daftar arsip/template untuk membuat perjalanan baru (clone barang)
app.post('/api/daftar/:id/pakai-template', requireUser, async (req, res, next) => {
  try {
    const sourceId = Number(req.params.id);
    if (!Number.isInteger(sourceId)) return res.status(400).json({ error: 'ID template tidak valid.' });

    const pool = await getPool();
    const member = await getMemberForDaftar(pool, sourceId, { user: req.user, guestMember: null });
    if (!member) {
      return res.status(403).json({ error: 'Kamu tidak memiliki akses ke template ini.' });
    }

    const [source] = await hydrateDaftarByIds(pool, [sourceId]);
    if (!source) return res.status(404).json({ error: 'Template tidak ditemukan.' });

    const judul = String(req.body.judul || source.judul).trim();
    if (!judul) return res.status(400).json({ error: 'Nama daftar baru wajib diisi.' });
    const keterangan = req.body.keterangan !== undefined
      ? (req.body.keterangan ? String(req.body.keterangan).trim() : null)
      : source.keterangan;
    const tanggalBerangkat = req.body.tanggalBerangkat || null;
    const tanggalPulang = req.body.tanggalPulang || null;

    let kode = generateShareCode(5);
    for (let i = 0; i < 5; i++) {
      const exists = await pool
        .request()
        .input('kode', sql.NVarChar(12), kode)
        .query('SELECT id_daftar FROM dbo.daftar WHERE kode_bagikan = @kode');
      if (exists.recordset.length === 0) break;
      kode = generateShareCode(6);
    }

    const createdRes = await pool
      .request()
      .input('judul', sql.NVarChar(100), judul)
      .input('ket', sql.NVarChar(sql.MAX), keterangan)
      .input('berangkat', sql.Date, tanggalBerangkat)
      .input('pulang', sql.Date, tanggalPulang)
      .input('kode', sql.NVarChar(12), kode)
      .input('foto', sql.NVarChar(255), source.fotoPerjalanan || null)
      .query(`
        INSERT INTO dbo.daftar (judul, keterangan, tanggal_berangkat, tanggal_pulang, kode_bagikan, link_aktif, diarsipkan, foto_perjalanan)
        OUTPUT INSERTED.id_daftar
        VALUES (@judul, @ket, @berangkat, @pulang, @kode, 1, 0, @foto)
      `);
    const newDaftarId = createdRes.recordset[0].id_daftar;

    await pool
      .request()
      .input('id_daftar', sql.Int, newDaftarId)
      .input('id_user', sql.Int, req.user.id_user)
      .input('nama', sql.NVarChar(50), req.user.nama_panggilan)
      .input('token', sql.NVarChar(64), generateToken(24))
      .query(`
        INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
        VALUES (@id_daftar, @id_user, @nama, N'pemilik', @token)
      `);

    for (const item of source.barang) {
      await pool
        .request()
        .input('id_daftar', sql.Int, newDaftarId)
        .input('nama', sql.NVarChar(100), item.nama)
        .input('jumlah', sql.Int, item.jumlah)
        .input('kategori', sql.NVarChar(30), item.kategori)
        .input('ket', sql.NVarChar(sql.MAX), item.keterangan)
        .input('foto', sql.NVarChar(255), item.foto)
        .query(`
          INSERT INTO dbo.barang (id_daftar, nama_barang, jumlah, kategori, keterangan, foto_barang, sudah_dikemas)
          VALUES (@id_daftar, @nama, @jumlah, @kategori, @ket, @foto, 0)
        `);
    }

    await createNotification(pool, {
      userId: req.user.id_user,
      daftarId: newDaftarId,
      judul: 'Daftar dibuat dari template',
      pesan: `"${judul}" siap dipakai dengan ${source.barang.length} barang dari template "${source.judul}".`,
      tipe: 'arsip',
    });

    const [created] = await hydrateDaftarByIds(pool, [newDaftarId]);
    res.status(201).json({ daftar: created });
  } catch (err) {
    next(err);
  }
});

// ---------------- Notifikasi ----------------

app.get('/api/notifikasi', requireUser, async (req, res, next) => {
  try {
    const pool = await getPool();
    const listRes = await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .query(`
        SELECT TOP 50 id_notifikasi, id_user, id_daftar, judul, pesan, tipe, sudah_dibaca, tanggal_dibuat
        FROM dbo.notifikasi
        WHERE id_user = @id_user
        ORDER BY tanggal_dibuat DESC, id_notifikasi DESC
      `);

    const items = listRes.recordset.map(serializeNotifikasi);
    const unreadCount = items.filter((n) => !n.sudahDibaca).length;
    res.json({ notifikasi: items, unreadCount });
  } catch (err) {
    next(err);
  }
});

app.post('/api/notifikasi/pengingat', requireUser, async (req, res, next) => {
  try {
    const daftarId = req.body.daftarId ? Number(req.body.daftarId) : null;
    const judul = String(req.body.judul || 'Pengingat perjalanan').trim();
    const pesan = String(
      req.body.pesan || 'Jangan lupa cek ulang semua barang bawaanmu sebelum berangkat atau pulang.'
    ).trim();

    const pool = await getPool();
    await createNotification(pool, {
      userId: req.user.id_user,
      daftarId: Number.isInteger(daftarId) ? daftarId : null,
      judul,
      pesan,
      tipe: 'pengingat',
    });
    res.status(201).json({ ok: true });
  } catch (err) {
    next(err);
  }
});

app.patch('/api/notifikasi/baca-semua', requireUser, async (req, res, next) => {
  try {
    const pool = await getPool();
    await pool
      .request()
      .input('id_user', sql.Int, req.user.id_user)
      .query('UPDATE dbo.notifikasi SET sudah_dibaca = 1 WHERE id_user = @id_user AND sudah_dibaca = 0');
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

app.patch('/api/notifikasi/:id/baca', requireUser, async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id)) return res.status(400).json({ error: 'ID notifikasi tidak valid.' });

    const pool = await getPool();
    await pool
      .request()
      .input('id', sql.Int, id)
      .input('id_user', sql.Int, req.user.id_user)
      .query('UPDATE dbo.notifikasi SET sudah_dibaca = 1 WHERE id_notifikasi = @id AND id_user = @id_user');
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

app.delete('/api/notifikasi/:id', requireUser, async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id)) return res.status(400).json({ error: 'ID notifikasi tidak valid.' });

    const pool = await getPool();
    await pool
      .request()
      .input('id', sql.Int, id)
      .input('id_user', sql.Int, req.user.id_user)
      .query('DELETE FROM dbo.notifikasi WHERE id_notifikasi = @id AND id_user = @id_user');
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

// ---------------- Barang & Foto ----------------

app.post('/api/daftar/:id/barang', upload.single('foto'), async (req, res, next) => {
  try {
    const daftarId = Number(req.params.id);
    if (!Number.isInteger(daftarId)) return res.status(400).json({ error: 'ID daftar tidak valid.' });

    const actor = await resolveActor(req);
    const pool = await getPool();
    const member = await getMemberForDaftar(pool, daftarId, actor);
    if (!member) {
      return res.status(403).json({ error: 'Kamu bukan anggota daftar ini.' });
    }

    const nama = String(req.body.nama || req.body.nama_barang || '').trim();
    const jumlah = Math.max(1, Number(req.body.jumlah || 1));
    const kategori = String(req.body.kategori || 'Perlengkapan').trim();
    const keterangan = req.body.keterangan ? String(req.body.keterangan).trim() : null;
    const foto = req.file ? req.file.filename : (req.body.foto || null);
    const dariModePulang = req.body.dariModePulang === 'true' || req.body.dariModePulang === true;

    if (!nama) return res.status(400).json({ error: 'Nama barang wajib diisi.' });

    const inserted = await pool
      .request()
      .input('id_daftar', sql.Int, daftarId)
      .input('nama', sql.NVarChar(100), nama)
      .input('jumlah', sql.Int, jumlah)
      .input('kategori', sql.NVarChar(30), kategori)
      .input('ket', sql.NVarChar(sql.MAX), keterangan)
      .input('foto', sql.NVarChar(255), foto)
      .input('dikemas', sql.Bit, dariModePulang ? 1 : 0)
      .query(`
        INSERT INTO dbo.barang (id_daftar, nama_barang, jumlah, kategori, keterangan, foto_barang, sudah_dikemas, sudah_dikemas_pulang)
        OUTPUT INSERTED.*
        VALUES (@id_daftar, @nama, @jumlah, @kategori, @ket, @foto, @dikemas, 0)
      `);

    res.status(201).json({ barang: serializeBarang(inserted.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

app.put('/api/barang/:id', upload.single('foto'), async (req, res, next) => {
  try {
    const barangId = Number(req.params.id);
    if (!Number.isInteger(barangId)) return res.status(400).json({ error: 'ID barang tidak valid.' });

    const pool = await getPool();
    const existingRes = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query('SELECT * FROM dbo.barang WHERE id_barang = @id');
    if (existingRes.recordset.length === 0) {
      return res.status(404).json({ error: 'Barang tidak ditemukan.' });
    }
    const cur = existingRes.recordset[0];

    const actor = await resolveActor(req);
    const member = await getMemberForDaftar(pool, cur.id_daftar, actor);
    if (!member) return res.status(403).json({ error: 'Kamu bukan anggota daftar ini.' });

    const nama = req.body.nama !== undefined ? String(req.body.nama).trim() : cur.nama_barang;
    if (!nama) return res.status(400).json({ error: 'Nama barang tidak boleh kosong.' });

    const jumlah = req.body.jumlah !== undefined ? Math.max(1, Number(req.body.jumlah)) : cur.jumlah;
    const kategori = req.body.kategori !== undefined ? String(req.body.kategori).trim() : cur.kategori;
    const keterangan = req.body.keterangan !== undefined
      ? (req.body.keterangan ? String(req.body.keterangan).trim() : null)
      : cur.keterangan;

    let foto = cur.foto_barang;
    if (req.file) {
      foto = req.file.filename;
    } else if (req.body.hapusFoto === 'true' || req.body.hapusFoto === true) {
      foto = null;
    }

    await pool
      .request()
      .input('id', sql.Int, barangId)
      .input('nama', sql.NVarChar(100), nama)
      .input('jumlah', sql.Int, jumlah)
      .input('kategori', sql.NVarChar(30), kategori)
      .input('ket', sql.NVarChar(sql.MAX), keterangan)
      .input('foto', sql.NVarChar(255), foto)
      .query(`
        UPDATE dbo.barang
        SET nama_barang = @nama,
            jumlah = @jumlah,
            kategori = @kategori,
            keterangan = @ket,
            foto_barang = @foto,
            tanggal_diubah = SYSDATETIME()
        WHERE id_barang = @id
      `);

    const refreshed = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query(`
        SELECT b.*, p.nama_pembawa, p.token_pembawa, p.tanggal_dipilih
        FROM dbo.barang b
        LEFT JOIN dbo.pembawa p ON p.id_barang = b.id_barang
        WHERE b.id_barang = @id
      `);

    res.json({ barang: serializeBarang(refreshed.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

app.delete('/api/barang/:id', async (req, res, next) => {
  try {
    const barangId = Number(req.params.id);
    if (!Number.isInteger(barangId)) return res.status(400).json({ error: 'ID barang tidak valid.' });

    const pool = await getPool();
    const existingRes = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query('SELECT id_daftar FROM dbo.barang WHERE id_barang = @id');
    if (existingRes.recordset.length === 0) {
      return res.status(404).json({ error: 'Barang tidak ditemukan.' });
    }

    const actor = await resolveActor(req);
    const member = await getMemberForDaftar(pool, existingRes.recordset[0].id_daftar, actor);
    if (!member) return res.status(403).json({ error: 'Kamu bukan anggota daftar ini.' });

    await pool.request().input('id', sql.Int, barangId).query('DELETE FROM dbo.barang WHERE id_barang = @id');
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

app.patch('/api/barang/:id/bawa', async (req, res, next) => {
  try {
    const barangId = Number(req.params.id);
    if (!Number.isInteger(barangId)) return res.status(400).json({ error: 'ID barang tidak valid.' });

    const pool = await getPool();
    const existingRes = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query(`
        SELECT b.id_barang, b.id_daftar, p.nama_pembawa, p.token_pembawa
        FROM dbo.barang b
        LEFT JOIN dbo.pembawa p ON p.id_barang = b.id_barang
        WHERE b.id_barang = @id
      `);

    if (existingRes.recordset.length === 0) {
      return res.status(404).json({ error: 'Barang tidak ditemukan.' });
    }
    const row = existingRes.recordset[0];

    const actor = await resolveActor(req);
    const member = await getMemberForDaftar(pool, row.id_daftar, actor);
    if (!member) return res.status(403).json({ error: 'Kamu bukan anggota daftar ini.' });

    if (!row.token_pembawa) {
      await pool
        .request()
        .input('id_barang', sql.Int, barangId)
        .input('nama', sql.NVarChar(50), member.nama_tampil)
        .input('token', sql.NVarChar(64), member.token_akses)
        .query(`
          INSERT INTO dbo.pembawa (id_barang, nama_pembawa, token_pembawa)
          VALUES (@id_barang, @nama, @token)
        `);
      // Kirim notifikasi ke pemilik daftar jika bukan pemilik sendiri yang memilih
      const ownerRes = await pool
        .request()
        .input('id_daftar', sql.Int, row.id_daftar)
        .input('id_barang', sql.Int, barangId)
        .query(`
          SELECT a.id_user, d.judul, b.nama_barang
          FROM dbo.anggota a
          INNER JOIN dbo.daftar d ON d.id_daftar = a.id_daftar
          INNER JOIN dbo.barang b ON b.id_barang = @id_barang
          WHERE a.id_daftar = @id_daftar AND a.peran = N'pemilik' AND a.id_user IS NOT NULL
        `);
      const owner = ownerRes.recordset[0];
      if (owner && owner.id_user !== member.id_user) {
        await createNotification(pool, {
          userId: owner.id_user,
          daftarId: row.id_daftar,
          judul: `${member.nama_tampil} mengambil barang`,
          pesan: `${member.nama_tampil} menandai "${owner.nama_barang}" di ${owner.judul}.`,
          tipe: 'grup',
        });
      }
    } else if (row.token_pembawa === member.token_akses) {
      await pool
        .request()
        .input('id_barang', sql.Int, barangId)
        .query('DELETE FROM dbo.pembawa WHERE id_barang = @id_barang');
    } else {
      return res.status(409).json({ error: `Barang ini sudah dibawa oleh ${row.nama_pembawa}.` });
    }

    await pool
      .request()
      .input('id', sql.Int, barangId)
      .query('UPDATE dbo.barang SET tanggal_diubah = SYSDATETIME() WHERE id_barang = @id');

    const refreshed = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query(`
        SELECT b.*, p.nama_pembawa, p.token_pembawa, p.tanggal_dipilih
        FROM dbo.barang b
        LEFT JOIN dbo.pembawa p ON p.id_barang = b.id_barang
        WHERE b.id_barang = @id
      `);

    res.json({ barang: serializeBarang(refreshed.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

app.patch('/api/barang/:id/kemas', async (req, res, next) => {
  try {
    const barangId = Number(req.params.id);
    if (!Number.isInteger(barangId)) return res.status(400).json({ error: 'ID barang tidak valid.' });

    const mode = String(req.body.mode || 'berangkat').toLowerCase() === 'pulang' ? 'pulang' : 'berangkat';
    const col = mode === 'pulang' ? 'sudah_dikemas_pulang' : 'sudah_dikemas';

    const pool = await getPool();
    const existingRes = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query('SELECT id_daftar, sudah_dikemas, sudah_dikemas_pulang FROM dbo.barang WHERE id_barang = @id');
    if (existingRes.recordset.length === 0) {
      return res.status(404).json({ error: 'Barang tidak ditemukan.' });
    }
    const cur = existingRes.recordset[0];

    const actor = await resolveActor(req);
    const member = await getMemberForDaftar(pool, cur.id_daftar, actor);
    if (!member) return res.status(403).json({ error: 'Kamu bukan anggota daftar ini.' });

    const currentVal = mode === 'pulang' ? Boolean(cur.sudah_dikemas_pulang) : Boolean(cur.sudah_dikemas);
    const nextVal = req.body.sudahDikemas !== undefined ? Boolean(req.body.sudahDikemas) : !currentVal;

    await pool
      .request()
      .input('id', sql.Int, barangId)
      .input('val', sql.Bit, nextVal ? 1 : 0)
      .query(`
        UPDATE dbo.barang
        SET ${col} = @val, tanggal_diubah = SYSDATETIME()
        WHERE id_barang = @id
      `);

    const refreshed = await pool
      .request()
      .input('id', sql.Int, barangId)
      .query(`
        SELECT b.*, p.nama_pembawa, p.token_pembawa, p.tanggal_dipilih
        FROM dbo.barang b
        LEFT JOIN dbo.pembawa p ON p.id_barang = b.id_barang
        WHERE b.id_barang = @id
      `);

    res.json({ barang: serializeBarang(refreshed.recordset[0]) });
  } catch (err) {
    next(err);
  }
});

app.post('/api/daftar/:id/reset-kemas', requireUser, async (req, res, next) => {
  try {
    const daftarId = Number(req.params.id);
    if (!Number.isInteger(daftarId)) return res.status(400).json({ error: 'ID daftar tidak valid.' });

    const mode = String(req.body.mode || 'berangkat').toLowerCase() === 'pulang' ? 'pulang' : 'berangkat';
    const col = mode === 'pulang' ? 'sudah_dikemas_pulang' : 'sudah_dikemas';

    const pool = await getPool();
    const member = await getMemberForDaftar(pool, daftarId, { user: req.user, guestMember: null });
    if (!member || member.peran !== 'pemilik') {
      return res.status(403).json({ error: 'Hanya pemilik daftar yang dapat mereset centang.' });
    }

    await pool
      .request()
      .input('id', sql.Int, daftarId)
      .query(`UPDATE dbo.barang SET ${col} = 0, tanggal_diubah = SYSDATETIME() WHERE id_daftar = @id`);

    const [updated] = await hydrateDaftarByIds(pool, [daftarId]);
    res.json({ daftar: updated });
  } catch (err) {
    next(err);
  }
});

// ---------------- Undangan & Tamu ----------------

app.get('/api/invite/:kode', async (req, res, next) => {
  try {
    const kode = String(req.params.kode || '').trim().toLowerCase();
    const pool = await getPool();
    const found = await pool
      .request()
      .input('kode', sql.NVarChar(12), kode)
      .query('SELECT id_daftar, link_aktif FROM dbo.daftar WHERE LOWER(kode_bagikan) = @kode');

    if (found.recordset.length === 0) {
      return res.status(404).json({ error: 'Link undangan tidak ditemukan.' });
    }
    if (!found.recordset[0].link_aktif) {
      return res.status(403).json({ error: 'Link undangan sedang dinonaktifkan oleh pemilik.' });
    }

    const [daftar] = await hydrateDaftarByIds(pool, [found.recordset[0].id_daftar]);
    const pemilik = daftar.anggota.find((a) => a.peran === 'pemilik');

    res.json({
      invite: {
        id: daftar.id,
        judul: daftar.judul,
        keterangan: daftar.keterangan,
        tanggalBerangkat: daftar.tanggalBerangkat,
        tanggalPulang: daftar.tanggalPulang,
        kodeBagikan: daftar.kodeBagikan,
        pemilikNama: pemilik ? pemilik.namaTampil : 'Teman',
        totalBarang: daftar.barang.length,
        anggota: daftar.anggota.map((a) => ({
          id: a.id,
          namaTampil: a.namaTampil,
          peran: a.peran,
        })),
      },
    });
  } catch (err) {
    next(err);
  }
});

app.post('/api/invite/:kode/join', async (req, res, next) => {
  try {
    const kode = String(req.params.kode || '').trim().toLowerCase();
    const pool = await getPool();
    const found = await pool
      .request()
      .input('kode', sql.NVarChar(12), kode)
      .query('SELECT id_daftar, link_aktif FROM dbo.daftar WHERE LOWER(kode_bagikan) = @kode');

    if (found.recordset.length === 0) {
      return res.status(404).json({ error: 'Link undangan tidak ditemukan.' });
    }
    const daftarId = found.recordset[0].id_daftar;
    const linkAktif = Boolean(found.recordset[0].link_aktif);

    const actor = await resolveActor(req);

    // Jika user sudah login dan sudah anggota, tetap izinkan masuk walau link dimatikan
    if (actor.user) {
      const existing = await getMemberForDaftar(pool, daftarId, actor);
      if (existing) {
        const [daftar] = await hydrateDaftarByIds(pool, [daftarId]);
        return res.json({ tokenAkses: existing.token_akses, anggota: serializeAnggota(existing), daftar });
      }
      if (!linkAktif) {
        return res.status(403).json({ error: 'Link undangan sedang dinonaktifkan oleh pemilik.' });
      }

      const tokenAkses = generateToken(24);
      const inserted = await pool
        .request()
        .input('id_daftar', sql.Int, daftarId)
        .input('id_user', sql.Int, actor.user.id_user)
        .input('nama', sql.NVarChar(50), actor.user.nama_panggilan)
        .input('token', sql.NVarChar(64), tokenAkses)
        .query(`
          INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
          OUTPUT INSERTED.*
          VALUES (@id_daftar, @id_user, @nama, N'teman', @token)
        `);

      const [daftar] = await hydrateDaftarByIds(pool, [daftarId]);
      return res.status(201).json({
        tokenAkses,
        anggota: serializeAnggota(inserted.recordset[0]),
        daftar,
      });
    }

    // Mode tamu tanpa akun
    if (!linkAktif) {
      return res.status(403).json({ error: 'Link undangan sedang dinonaktifkan oleh pemilik.' });
    }

    const nama = String(req.body.nama || '').trim();
    if (!nama) return res.status(400).json({ error: 'Masukkan namamu dulu untuk bergabung.' });

    const tokenAkses = generateToken(24);
    const inserted = await pool
      .request()
      .input('id_daftar', sql.Int, daftarId)
      .input('nama', sql.NVarChar(50), nama)
      .input('token', sql.NVarChar(64), tokenAkses)
      .query(`
        INSERT INTO dbo.anggota (id_daftar, id_user, nama_tampil, peran, token_akses)
        OUTPUT INSERTED.*
        VALUES (@id_daftar, NULL, @nama, N'teman', @token)
      `);

    const [daftar] = await hydrateDaftarByIds(pool, [daftarId]);
    const pemilik = daftar.anggota.find((a) => a.peran === 'pemilik');
    if (pemilik && pemilik.userId) {
      await createNotification(pool, {
        userId: pemilik.userId,
        daftarId,
        judul: `${nama} bergabung ke daftar`,
        pesan: `${nama} baru saja masuk ke "${daftar.judul}" sebagai tamu.`,
        tipe: 'grup',
      });
    }
    res.status(201).json({
      tokenAkses,
      anggota: serializeAnggota(inserted.recordset[0]),
      daftar,
    });
  } catch (err) {
    next(err);
  }
});

// Halaman Web Undangan Dinamis (untuk dibuka dari WhatsApp)
app.get('/l/:kode', async (req, res, next) => {
  try {
    const kode = String(req.params.kode || '').trim().toLowerCase();
    const pool = await getPool();
    const found = await pool
      .request()
      .input('kode', sql.NVarChar(12), kode)
      .query('SELECT id_daftar, link_aktif FROM dbo.daftar WHERE LOWER(kode_bagikan) = @kode');

    if (found.recordset.length === 0) {
      return res.status(404).send('<h2>Undangan BarangKu tidak ditemukan.</h2>');
    }

    const [daftar] = await hydrateDaftarByIds(pool, [found.recordset[0].id_daftar]);
    const pemilik = daftar.anggota.find((a) => a.peran === 'pemilik');
    const deepLink = `barangku://daftar/${encodeURIComponent(daftar.kodeBagikan)}`;

    res.type('html').send(`<!doctype html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Undangan BarangKu — ${escapeHtml(daftar.judul)}</title>
  <style>
    body { font-family: system-ui, sans-serif; background: #FFFBF3; color: #002C6E; margin: 0; padding: 24px; display: flex; justify-content: center; }
    .card { max-width: 420px; width: 100%; background: #fff; border-radius: 24px; padding: 24px; box-shadow: 0 10px 30px rgba(0,44,110,.08); }
    .hero { background: #DBEAFE; border-radius: 18px; padding: 20px; margin-bottom: 18px; }
    .hero h1 { margin: 0 0 6px; font-size: 24px; }
    .meta { font-size: 14px; color: #5B6E91; margin-bottom: 18px; }
    .btn { display: block; text-align: center; background: #002C6E; color: #fff; text-decoration: none; padding: 14px; border-radius: 999px; font-weight: 700; }
    .code { margin-top: 14px; text-align: center; font-size: 13px; color: #5B6E91; }
  </style>
</head>
<body>
  <div class="card">
    <div class="hero">
      <h1>Hai!</h1>
      <div>${escapeHtml(pemilik ? pemilik.namaTampil : 'Teman')} mengajakmu ke <strong>${escapeHtml(daftar.judul)}</strong>.</div>
    </div>
    <div class="meta">
      ${daftar.barang.length} barang &bull; ${daftar.anggota.length} orang sudah gabung
      ${!daftar.linkAktif ? '<br/><strong>Link ini sedang dinonaktifkan oleh pemilik.</strong>' : ''}
    </div>
    <a class="btn" href="${deepLink}">Buka di BarangKu</a>
    <div class="code">Kode undangan: <strong>${escapeHtml(daftar.kodeBagikan)}</strong></div>
  </div>
</body>
</html>`);
  } catch (err) {
    next(err);
  }
});

// Error handler
app.use((err, _req, res, _next) => {
  console.error('[API Error]', err);
  res.status(500).json({ error: err.message || 'Terjadi kesalahan pada server.' });
});

function getLanIps() {
  const ips = [];
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const net of nets[name] || []) {
      if (net.family === 'IPv4' && !net.internal && !net.address.startsWith('169.254.')) {
        ips.push({ name, address: net.address });
      }
    }
  }
  return ips;
}

function findAdbPath() {
  const localAppData = process.env.LOCALAPPDATA;
  if (localAppData) {
    const candidate = path.join(localAppData, 'Android', 'Sdk', 'platform-tools', 'adb.exe');
    if (fs.existsSync(candidate)) return candidate;
  }
  return 'adb';
}

function ensureAdbReverse() {
  const adb = findAdbPath();
  execFile(adb, ['reverse', `tcp:${PORT}`, `tcp:${PORT}`], { windowsHide: true }, () => {
    // Abaikan jika tidak ada HP USB tersambung; akan dicoba lagi secara berkala.
  });
}

app.listen(PORT, '0.0.0.0', () => {
  console.log(`BarangKu API berjalan di http://127.0.0.1:${PORT} (DB: SQL Server ${process.env.DB_SERVER || '.\\SQLEXPRESS'})`);
  const lans = getLanIps();
  for (const l of lans) {
    console.log(`  LAN (${l.name}): http://${l.address}:${PORT}`);
  }
  ensureAdbReverse();
  setInterval(ensureAdbReverse, 10000);
});
