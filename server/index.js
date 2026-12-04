'use strict';

/**
 * SIPBAR CPL - REST API
 * Express + MySQL (mysql2, prepared statement).
 *
 * Aturan penting:
 * - updatedAt SELALU diisi server dengan NOW(3), bukan dari klien.
 * - Semua koneksi memakai zona waktu UTC agar tanggal konsisten dengan
 *   timestamp ISO 8601 yang dikirim aplikasi Flutter.
 * - Penghapusan bersifat soft delete (isDeleted = 1).
 * - POST /peminjaman memeriksa bentrok jadwal di dalam transaksi.
 */

require('dotenv').config();

const express = require('express');
const cors = require('cors');
const mysql = require('mysql2/promise');

const PORT = Number(process.env.PORT || 3000);
const DB_HOST = process.env.DB_HOST || '127.0.0.1';
const DB_PORT = Number(process.env.DB_PORT || 3306);
const DB_USER = process.env.DB_USER || 'root';
const DB_PASSWORD = process.env.DB_PASSWORD || '';
const DB_NAME = process.env.DB_NAME || 'sipbar_cpl';
const DB_CONNECTION_LIMIT = Number(process.env.DB_CONNECTION_LIMIT || 10);

const KATEGORI_BARANG = ['Elektronik', 'Ruangan', 'Perlengkapan'];
const KONDISI_BARANG = ['Baik', 'Cukup', 'Rusak'];
const STATUS_BARANG = ['Tersedia', 'Dipinjam'];
const STATUS_PEMINJAMAN = [
  'menunggu',
  'disetujui',
  'dipinjam',
  'dikembalikan',
  'ditolak',
  'dibatalkan',
  'bentrok',
];

const POLA_UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const POLA_TANGGAL = /^\d{4}-\d{2}-\d{2}$/;

const KOLOM_BARANG = `id, nama, kategori, organisasi, kondisi, deskripsi,
  status, createdAt, updatedAt, isDeleted`;

const KOLOM_PEMINJAMAN = `id, barangId, barangNama, peminjamNama, peminjamNim,
  organisasi, keperluan,
  DATE_FORMAT(tanggalPinjam, '%Y-%m-%d') AS tanggalPinjam,
  DATE_FORMAT(tanggalKembali, '%Y-%m-%d') AS tanggalKembali,
  status, catatan, alasanPenolakan, createdAt, updatedAt, isDeleted`;

const SYARAT_BENTROK = `barangId = ? AND id <> ? AND isDeleted = 0
  AND status IN ('disetujui','dipinjam')
  AND tanggalPinjam <= ? AND tanggalKembali >= ?`;

const pool = mysql.createPool({
  host: DB_HOST,
  port: DB_PORT,
  user: DB_USER,
  password: DB_PASSWORD,
  database: DB_NAME,
  waitForConnections: true,
  connectionLimit: DB_CONNECTION_LIMIT,
  queueLimit: 0,
  charset: 'utf8mb4',
  timezone: 'Z',
});

// mysql2/promise membungkus pool; ambil emitter yang tersedia agar
// "SET time_zone" dijalankan untuk setiap koneksi baru sebelum dipakai.
const emitterPool = typeof pool.on === 'function' ? pool : pool.pool;
emitterPool.on('connection', (connection) => {
  connection.query("SET time_zone = '+00:00'", (error) => {
    if (error) {
      console.error('[SIPBAR] Gagal set time_zone koneksi:', error.message);
    }
  });
});

class HttpError extends Error {
  constructor(status, code, message) {
    super(message);
    this.name = 'HttpError';
    this.status = status;
    this.code = code;
  }
}

function gagal(status, code, message) {
  throw new HttpError(status, code, message);
}

function asyncHandler(fn) {
  return (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
}

function kirimError(res, status, code, message) {
  return res.status(status).json({ error: code, message });
}

// ---------------------------------------------------------------------------
// Validasi input
// ---------------------------------------------------------------------------

function uuidWajib(value, field) {
  if (typeof value !== 'string' || !POLA_UUID.test(value)) {
    gagal(400, 'validasi', `${field} harus berupa UUID yang valid.`);
  }
  return value.toLowerCase();
}

function teksWajib(value, field, maksimal) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    gagal(400, 'validasi', `${field} wajib diisi.`);
  }
  const hasil = value.trim();
  if (hasil.length > maksimal) {
    gagal(400, 'validasi', `${field} maksimal ${maksimal} karakter.`);
  }
  return hasil;
}

function teksOpsional(value, field, maksimal, bawaan = '') {
  if (value == null) {
    return bawaan;
  }
  if (typeof value !== 'string') {
    gagal(400, 'validasi', `${field} harus berupa teks.`);
  }
  const hasil = value.trim();
  if (hasil.length > maksimal) {
    gagal(400, 'validasi', `${field} maksimal ${maksimal} karakter.`);
  }
  return hasil;
}

function enumWajib(value, daftar, field) {
  if (typeof value !== 'string' || !daftar.includes(value)) {
    gagal(
      400,
      'validasi',
      `${field} harus salah satu dari: ${daftar.join(', ')}.`,
    );
  }
  return value;
}

function tanggalWajib(value, field) {
  if (typeof value !== 'string' || !POLA_TANGGAL.test(value)) {
    gagal(400, 'validasi', `${field} harus berformat yyyy-MM-dd.`);
  }
  const tanggal = new Date(`${value}T00:00:00.000Z`);
  if (
    Number.isNaN(tanggal.getTime()) ||
    tanggal.toISOString().slice(0, 10) !== value
  ) {
    gagal(400, 'validasi', `${field} bukan tanggal yang valid.`);
  }
  return value;
}

/** Mengubah ISO 8601 dari klien menjadi DATETIME MySQL (UTC). */
function keMysqlDateTime(value) {
  const tanggal = new Date(value);
  if (Number.isNaN(tanggal.getTime())) {
    return null;
  }
  return tanggal.toISOString().slice(0, 23).replace('T', ' ');
}

function parameterSince(value) {
  if (value == null || value === '') {
    return null;
  }
  const hasil = keMysqlDateTime(value);
  if (hasil == null) {
    gagal(400, 'validasi', 'Parameter since harus berupa timestamp ISO 8601.');
  }
  return hasil;
}

function createdAtDariKlien(value) {
  if (value == null || value === '') {
    return null;
  }
  return keMysqlDateTime(value);
}

// ---------------------------------------------------------------------------
// Pemetaan baris MySQL -> JSON
// ---------------------------------------------------------------------------

function keIso(value) {
  if (value == null) {
    return null;
  }
  const tanggal = value instanceof Date ? value : new Date(value);
  return Number.isNaN(tanggal.getTime()) ? null : tanggal.toISOString();
}

function mapBarang(baris) {
  return {
    id: baris.id,
    nama: baris.nama,
    kategori: baris.kategori,
    organisasi: baris.organisasi,
    kondisi: baris.kondisi,
    deskripsi: baris.deskripsi ?? '',
    status: baris.status,
    createdAt: keIso(baris.createdAt),
    updatedAt: keIso(baris.updatedAt),
    isDeleted: Number(baris.isDeleted) === 1,
  };
}

function mapPeminjaman(baris) {
  return {
    id: baris.id,
    barangId: baris.barangId,
    barangNama: baris.barangNama,
    peminjamNama: baris.peminjamNama,
    peminjamNim: baris.peminjamNim,
    organisasi: baris.organisasi ?? '',
    keperluan: baris.keperluan ?? '',
    tanggalPinjam: String(baris.tanggalPinjam),
    tanggalKembali: String(baris.tanggalKembali),
    status: baris.status,
    catatan: baris.catatan ?? '',
    alasanPenolakan: baris.alasanPenolakan ?? null,
    createdAt: keIso(baris.createdAt),
    updatedAt: keIso(baris.updatedAt),
    isDeleted: Number(baris.isDeleted) === 1,
  };
}

// ---------------------------------------------------------------------------
// Query bantu
// ---------------------------------------------------------------------------

async function ambilBarang(id) {
  const [baris] = await pool.query(
    `SELECT ${KOLOM_BARANG} FROM barang WHERE id = ? LIMIT 1`,
    [id],
  );
  return baris.length > 0 ? baris[0] : null;
}

async function ambilPeminjaman(id, hanyaAktif = true) {
  const syarat = hanyaAktif ? 'id = ? AND isDeleted = 0' : 'id = ?';
  const [baris] = await pool.query(
    `SELECT ${KOLOM_PEMINJAMAN} FROM peminjaman WHERE ${syarat} LIMIT 1`,
    [id],
  );
  return baris.length > 0 ? baris[0] : null;
}

// ---------------------------------------------------------------------------
// Barang
// ---------------------------------------------------------------------------

function bacaBarang(body) {
  const data = body || {};
  return {
    id: uuidWajib(data.id, 'id'),
    nama: teksWajib(data.nama, 'nama', 100),
    kategori: enumWajib(data.kategori, KATEGORI_BARANG, 'kategori'),
    organisasi: teksWajib(data.organisasi, 'organisasi', 100),
    kondisi: enumWajib(data.kondisi, KONDISI_BARANG, 'kondisi'),
    deskripsi: teksOpsional(data.deskripsi, 'deskripsi', 2000, ''),
    status:
      data.status == null
        ? 'Tersedia'
        : enumWajib(data.status, STATUS_BARANG, 'status'),
  };
}

const app = express();
app.use(cors({ exposedHeaders: ['X-Server-Time'] }));
app.use(express.json({ limit: '1mb' }));

app.get(
  '/health',
  asyncHandler(async (req, res) => {
    const [baris] = await pool.query(
      `SELECT DATABASE() AS database_name, NOW(3) AS waktu,
        @@session.time_zone AS zona`,
    );
    return res.json({
      status: 'ok',
      database: baris[0].database_name,
      waktuServer: keIso(baris[0].waktu),
      zonaWaktu: baris[0].zona,
    });
  }),
);

app.get(
  '/barang',
  asyncHandler(async (req, res) => {
    const since = parameterSince(req.query.since);
    const waktuServer = new Date().toISOString();
    const sqlPilih = `SELECT ${KOLOM_BARANG} FROM barang`;
    const [baris] =
      since == null
        ? await pool.query(`${sqlPilih} ORDER BY updatedAt ASC`)
        : await pool.query(
            `${sqlPilih} WHERE updatedAt > ? ORDER BY updatedAt ASC`,
            [since],
          );
    return res.set('X-Server-Time', waktuServer).json(baris.map(mapBarang));
  }),
);

app.post(
  '/barang',
  asyncHandler(async (req, res) => {
    const data = bacaBarang(req.body);
    const createdAt = createdAtDariKlien((req.body || {}).createdAt);
    await pool.query(
      `INSERT INTO barang
         (id, nama, kategori, organisasi, kondisi, deskripsi, status,
          createdAt, updatedAt, isDeleted)
       VALUES (?, ?, ?, ?, ?, ?, ?, IFNULL(?, NOW(3)), NOW(3), 0)
       ON DUPLICATE KEY UPDATE
         nama = VALUES(nama),
         kategori = VALUES(kategori),
         organisasi = VALUES(organisasi),
         kondisi = VALUES(kondisi),
         deskripsi = VALUES(deskripsi),
         status = VALUES(status),
         updatedAt = NOW(3),
         isDeleted = 0`,
      [
        data.id,
        data.nama,
        data.kategori,
        data.organisasi,
        data.kondisi,
        data.deskripsi,
        data.status,
        createdAt,
      ],
    );
    const baris = await ambilBarang(data.id);
    return res.status(200).json(mapBarang(baris));
  }),
);

app.put(
  '/barang/:id',
  asyncHandler(async (req, res) => {
    const id = uuidWajib(req.params.id, 'id');
    const lama = await ambilBarang(id);
    if (lama == null) {
      gagal(404, 'tidak_ditemukan', 'Barang tidak ditemukan.');
    }
    // Gabungkan agar PUT parsial tidak mengosongkan kolom lain.
    const data = bacaBarang({ ...mapBarang(lama), ...(req.body || {}), id });
    await pool.query(
      `UPDATE barang SET
         nama = ?, kategori = ?, organisasi = ?, kondisi = ?,
         deskripsi = ?, status = ?, updatedAt = NOW(3), isDeleted = 0
       WHERE id = ?`,
      [
        data.nama,
        data.kategori,
        data.organisasi,
        data.kondisi,
        data.deskripsi,
        data.status,
        id,
      ],
    );
    const baris = await ambilBarang(id);
    return res.json(mapBarang(baris));
  }),
);

app.delete(
  '/barang/:id',
  asyncHandler(async (req, res) => {
    const id = uuidWajib(req.params.id, 'id');
    const lama = await ambilBarang(id);
    if (lama == null) {
      gagal(404, 'tidak_ditemukan', 'Barang tidak ditemukan.');
    }
    await pool.query(
      'UPDATE barang SET isDeleted = 1, updatedAt = NOW(3) WHERE id = ?',
      [id],
    );
    return res.json({ message: 'Barang dihapus (soft delete).', id });
  }),
);

// ---------------------------------------------------------------------------
// Peminjaman
// ---------------------------------------------------------------------------

function bacaPeminjaman(body) {
  const data = body || {};
  const tanggalPinjam = tanggalWajib(data.tanggalPinjam, 'tanggalPinjam');
  const tanggalKembali = tanggalWajib(
    data.tanggalKembali,
    'tanggalKembali',
  );
  if (tanggalKembali < tanggalPinjam) {
    gagal(
      400,
      'validasi',
      'tanggalKembali tidak boleh sebelum tanggalPinjam.',
    );
  }
  return {
    id: uuidWajib(data.id, 'id'),
    barangId: uuidWajib(data.barangId, 'barangId'),
    barangNama: teksWajib(data.barangNama, 'barangNama', 100),
    peminjamNama: teksWajib(data.peminjamNama, 'peminjamNama', 100),
    peminjamNim: teksWajib(data.peminjamNim, 'peminjamNim', 20),
    organisasi: teksOpsional(data.organisasi, 'organisasi', 100, ''),
    keperluan: teksOpsional(data.keperluan, 'keperluan', 2000, ''),
    tanggalPinjam,
    tanggalKembali,
    status:
      data.status == null
        ? 'menunggu'
        : enumWajib(data.status, STATUS_PEMINJAMAN, 'status'),
    catatan: teksOpsional(data.catatan, 'catatan', 255, ''),
    alasanPenolakan: teksOpsional(
      data.alasanPenolakan,
      'alasanPenolakan',
      255,
      null,
    ),
  };
}

/**
 * PUT boleh parsial: field yang tidak dikirim memakai nilai lama.
 * Nilai lama berasal dari mapPeminjaman sehingga tanggalnya sudah yyyy-MM-dd.
 */
function gabungPeminjaman(body, lama) {
  const data = body || {};
  const hasil = {
    id: lama.id,
    barangId:
      data.barangId == null
        ? lama.barangId
        : uuidWajib(data.barangId, 'barangId'),
    barangNama:
      data.barangNama == null
        ? lama.barangNama
        : teksWajib(data.barangNama, 'barangNama', 100),
    peminjamNama:
      data.peminjamNama == null
        ? lama.peminjamNama
        : teksWajib(data.peminjamNama, 'peminjamNama', 100),
    peminjamNim:
      data.peminjamNim == null
        ? lama.peminjamNim
        : teksWajib(data.peminjamNim, 'peminjamNim', 20),
    organisasi:
      data.organisasi == null
        ? lama.organisasi
        : teksOpsional(data.organisasi, 'organisasi', 100, ''),
    keperluan:
      data.keperluan == null
        ? lama.keperluan
        : teksOpsional(data.keperluan, 'keperluan', 2000, ''),
    tanggalPinjam:
      data.tanggalPinjam == null
        ? lama.tanggalPinjam
        : tanggalWajib(data.tanggalPinjam, 'tanggalPinjam'),
    tanggalKembali:
      data.tanggalKembali == null
        ? lama.tanggalKembali
        : tanggalWajib(data.tanggalKembali, 'tanggalKembali'),
    status:
      data.status == null
        ? lama.status
        : enumWajib(data.status, STATUS_PEMINJAMAN, 'status'),
    catatan:
      data.catatan == null
        ? lama.catatan
        : teksOpsional(data.catatan, 'catatan', 255, ''),
    alasanPenolakan:
      data.alasanPenolakan === undefined
        ? lama.alasanPenolakan
        : teksOpsional(data.alasanPenolakan, 'alasanPenolakan', 255, null),
  };
  if (hasil.tanggalKembali < hasil.tanggalPinjam) {
    gagal(
      400,
      'validasi',
      'tanggalKembali tidak boleh sebelum tanggalPinjam.',
    );
  }
  return hasil;
}

app.get(
  '/peminjaman',
  asyncHandler(async (req, res) => {
    const since = parameterSince(req.query.since);
    const waktuServer = new Date().toISOString();
    const sqlPilih = `SELECT ${KOLOM_PEMINJAMAN} FROM peminjaman`;
    const [baris] =
      since == null
        ? await pool.query(`${sqlPilih} ORDER BY updatedAt ASC`)
        : await pool.query(
            `${sqlPilih} WHERE updatedAt > ? ORDER BY updatedAt ASC`,
            [since],
          );
    return res
      .set('X-Server-Time', waktuServer)
      .json(baris.map(mapPeminjaman));
  }),
);

app.post(
  '/peminjaman',
  asyncHandler(async (req, res) => {
    const data = bacaPeminjaman(req.body);
    const createdAt = createdAtDariKlien((req.body || {}).createdAt);
    const koneksi = await pool.getConnection();
    try {
      await koneksi.beginTransaction();

      const [barang] = await koneksi.query(
        'SELECT id FROM barang WHERE id = ? AND isDeleted = 0 LIMIT 1',
        [data.barangId],
      );
      if (barang.length === 0) {
        gagal(400, 'validasi', 'Barang tidak ditemukan atau sudah dihapus.');
      }

      // Cek bentrok dalam transaksi: baris yang mengunci jadwal di-lock agar
      // dua pengajuan bersamaan tidak sama-sama lolos.
      const [bentrok] = await koneksi.query(
        `SELECT id FROM peminjaman WHERE ${SYARAT_BENTROK} FOR UPDATE`,
        [data.barangId, data.id, data.tanggalKembali, data.tanggalPinjam],
      );
      if (bentrok.length > 0) {
        await koneksi.rollback();
        return res.status(409).json({
          error: 'bentrok',
          message: 'Jadwal bentrok dengan peminjaman lain',
        });
      }

      await koneksi.query(
        `INSERT INTO peminjaman
           (id, barangId, barangNama, peminjamNama, peminjamNim, organisasi,
            keperluan, tanggalPinjam, tanggalKembali, status, catatan,
            alasanPenolakan, createdAt, updatedAt, isDeleted)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, IFNULL(?, NOW(3)), NOW(3), 0)
         ON DUPLICATE KEY UPDATE
           barangId = VALUES(barangId),
           barangNama = VALUES(barangNama),
           peminjamNama = VALUES(peminjamNama),
           peminjamNim = VALUES(peminjamNim),
           organisasi = VALUES(organisasi),
           keperluan = VALUES(keperluan),
           tanggalPinjam = VALUES(tanggalPinjam),
           tanggalKembali = VALUES(tanggalKembali),
           status = VALUES(status),
           catatan = VALUES(catatan),
           alasanPenolakan = VALUES(alasanPenolakan),
           updatedAt = NOW(3),
           isDeleted = 0`,
        [
          data.id,
          data.barangId,
          data.barangNama,
          data.peminjamNama,
          data.peminjamNim,
          data.organisasi,
          data.keperluan,
          data.tanggalPinjam,
          data.tanggalKembali,
          data.status,
          data.catatan,
          data.alasanPenolakan,
          createdAt,
        ],
      );

      await koneksi.commit();
    } catch (error) {
      await koneksi.rollback().catch(() => {});
      throw error;
    } finally {
      koneksi.release();
    }

    const baris = await ambilPeminjaman(data.id, false);
    return res.status(200).json(mapPeminjaman(baris));
  }),
);

app.put(
  '/peminjaman/:id',
  asyncHandler(async (req, res) => {
    const id = uuidWajib(req.params.id, 'id');
    const koneksi = await pool.getConnection();
    let data;
    try {
      await koneksi.beginTransaction();
      const [barisLama] = await koneksi.query(
        `SELECT ${KOLOM_PEMINJAMAN} FROM peminjaman
         WHERE id = ? AND isDeleted = 0 FOR UPDATE`,
        [id],
      );
      if (barisLama.length === 0) {
        gagal(404, 'tidak_ditemukan', 'Peminjaman tidak ditemukan.');
      }

      const lama = mapPeminjaman(barisLama[0]);
      data = gabungPeminjaman(req.body || {}, lama);

      if (data.barangId !== lama.barangId) {
        const [barang] = await koneksi.query(
          'SELECT id FROM barang WHERE id = ? AND isDeleted = 0 LIMIT 1',
          [data.barangId],
        );
        if (barang.length === 0) {
          gagal(
            400,
            'validasi',
            'Barang tidak ditemukan atau sudah dihapus.',
          );
        }
      }

      // Validasi ulang saat status mengunci jadwal (disetujui/dipinjam).
      if (data.status === 'disetujui' || data.status === 'dipinjam') {
        const [bentrok] = await koneksi.query(
          `SELECT id FROM peminjaman WHERE ${SYARAT_BENTROK} FOR UPDATE`,
          [data.barangId, data.id, data.tanggalKembali, data.tanggalPinjam],
        );
        if (bentrok.length > 0) {
          await koneksi.rollback();
          return res.status(409).json({
            error: 'bentrok',
            message: 'Jadwal bentrok dengan peminjaman lain',
          });
        }
      }

      await koneksi.query(
        `UPDATE peminjaman SET
           barangId = ?, barangNama = ?, peminjamNama = ?, peminjamNim = ?,
           organisasi = ?, keperluan = ?, tanggalPinjam = ?, tanggalKembali = ?,
           status = ?, catatan = ?, alasanPenolakan = ?, updatedAt = NOW(3)
         WHERE id = ?`,
        [
          data.barangId,
          data.barangNama,
          data.peminjamNama,
          data.peminjamNim,
          data.organisasi,
          data.keperluan,
          data.tanggalPinjam,
          data.tanggalKembali,
          data.status,
          data.catatan,
          data.alasanPenolakan,
          id,
        ],
      );
      await koneksi.commit();
    } catch (error) {
      await koneksi.rollback().catch(() => {});
      throw error;
    } finally {
      koneksi.release();
    }

    const baris = await ambilPeminjaman(id, false);
    return res.json(mapPeminjaman(baris));
  }),
);

app.delete(
  '/peminjaman/:id',
  asyncHandler(async (req, res) => {
    const id = uuidWajib(req.params.id, 'id');
    const lama = await ambilPeminjaman(id, false);
    if (lama == null) {
      gagal(404, 'tidak_ditemukan', 'Peminjaman tidak ditemukan.');
    }
    await pool.query(
      'UPDATE peminjaman SET isDeleted = 1, updatedAt = NOW(3) WHERE id = ?',
      [id],
    );
    return res.json({ message: 'Peminjaman dihapus (soft delete).', id });
  }),
);

// ---------------------------------------------------------------------------
// Fallback & penanganan error
// ---------------------------------------------------------------------------

app.use((req, res) =>
  kirimError(res, 404, 'tidak_ditemukan', 'Endpoint tidak ditemukan.'),
);

app.use((error, req, res, next) => {
  if (res.headersSent) {
    return next(error);
  }
  if (error instanceof HttpError) {
    return kirimError(res, error.status, error.code, error.message);
  }
  if (error && error.type === 'entity.parse.failed') {
    return kirimError(res, 400, 'validasi', 'Body JSON tidak valid.');
  }
  if (error && error.code === 'ER_NO_REFERENCED_ROW_2') {
    return kirimError(
      res,
      400,
      'validasi',
      'Barang yang dirujuk tidak ditemukan.',
    );
  }
  if (error && error.code === 'ER_DATA_TOO_LONG') {
    return kirimError(
      res,
      400,
      'validasi',
      'Panjang teks melebihi batas kolom.',
    );
  }
  if (error && error.code === 'ER_DUP_ENTRY') {
    return kirimError(
      res,
      409,
      'duplikat',
      'Data dengan id tersebut sudah ada.',
    );
  }
  console.error('[SIPBAR] Kesalahan server:', error);
  return kirimError(res, 500, 'server', 'Terjadi kesalahan di server.');
});

// ---------------------------------------------------------------------------
// Menjalankan server
// ---------------------------------------------------------------------------

let server;

async function mulai() {
  try {
    const koneksi = await pool.getConnection();
    const [baris] = await koneksi.query(
      'SELECT DATABASE() AS db, @@session.time_zone AS zona',
    );
    koneksi.release();
    console.log(
      `[SIPBAR] MySQL terhubung: ${baris[0].db} (zona ${baris[0].zona})`,
    );

    server = app.listen(PORT, '0.0.0.0', () => {
      console.log(`[SIPBAR] REST API berjalan di http://localhost:${PORT}`);
      console.log(
        `[SIPBAR] Emulator Android memakai http://10.0.2.2:${PORT}`,
      );
    });
  } catch (error) {
    console.error('[SIPBAR] Gagal terhubung ke MySQL:', error.message);
    console.error(
      '[SIPBAR] Pastikan MySQL XAMPP berjalan dan server/.env sudah benar.',
    );
    process.exit(1);
  }
}

async function tutup(sinyal) {
  console.log(`[SIPBAR] Menerima ${sinyal}, menutup server...`);
  if (server) {
    server.close();
  }
  await pool.end().catch(() => {});
  process.exit(0);
}

process.on('SIGINT', () => {
  void tutup('SIGINT');
});
process.on('SIGTERM', () => {
  void tutup('SIGTERM');
});

mulai();