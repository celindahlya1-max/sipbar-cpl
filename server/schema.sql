-- ============================================================================
-- SIPBAR CPL - Skema Database MySQL
-- Sistem Peminjaman Barang Organisasi (UKM/HIMA)
--
-- Cara impor (lihat server/README.md):
--   C:\xampp\mysql\bin\mysql.exe -u root < server\schema.sql
-- atau impor file ini lewat phpMyAdmin.
--
-- PERINGATAN:
-- File ini menghapus tabel `peminjaman` dan `barang` lalu membuatnya ulang.
-- Impor ulang akan mengosongkan data yang sudah ada (cocok untuk demo).
-- ============================================================================

CREATE DATABASE IF NOT EXISTS sipbar_cpl
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE sipbar_cpl;

-- Semua waktu disimpan dalam UTC agar konsisten dengan ISO 8601 dari klien.
SET time_zone = '+00:00';

-- Anak (peminjaman) dihapus lebih dulu karena memiliki foreign key ke barang.
DROP TABLE IF EXISTS peminjaman;
DROP TABLE IF EXISTS barang;

CREATE TABLE barang (
  id CHAR(36) PRIMARY KEY,
  nama VARCHAR(100) NOT NULL,
  kategori ENUM('Elektronik','Ruangan','Perlengkapan') NOT NULL,
  organisasi VARCHAR(100) NOT NULL,
  kondisi ENUM('Baik','Cukup','Rusak') NOT NULL,
  deskripsi TEXT,
  status ENUM('Tersedia','Dipinjam') NOT NULL DEFAULT 'Tersedia',
  createdAt DATETIME(3) NOT NULL,
  updatedAt DATETIME(3) NOT NULL,
  isDeleted TINYINT(1) NOT NULL DEFAULT 0,
  INDEX idx_barang_updated (updatedAt)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci;

CREATE TABLE peminjaman (
  id CHAR(36) PRIMARY KEY,
  barangId CHAR(36) NOT NULL,
  barangNama VARCHAR(100) NOT NULL,
  peminjamNama VARCHAR(100) NOT NULL,
  peminjamNim VARCHAR(20) NOT NULL,
  organisasi VARCHAR(100),
  keperluan TEXT,
  tanggalPinjam DATE NOT NULL,
  tanggalKembali DATE NOT NULL,
  status ENUM('menunggu','disetujui','dipinjam','dikembalikan','ditolak','dibatalkan','bentrok') NOT NULL,
  catatan VARCHAR(255) DEFAULT '',
  alasanPenolakan VARCHAR(255) NULL,
  createdAt DATETIME(3) NOT NULL,
  updatedAt DATETIME(3) NOT NULL,
  isDeleted TINYINT(1) NOT NULL DEFAULT 0,
  FOREIGN KEY (barangId) REFERENCES barang(id),
  INDEX idx_pinjam_updated (updatedAt),
  INDEX idx_pinjam_bentrok (barangId, status, tanggalPinjam, tanggalKembali)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- Data contoh: 4 barang dengan id tetap.
-- Id ini dipakai dokumentasi dan pengujian, jangan diganti sembarangan.
-- ----------------------------------------------------------------------------
SET @waktu_seed = NOW(3);

INSERT INTO barang
  (id, nama, kategori, organisasi, kondisi, deskripsi, status, createdAt, updatedAt, isDeleted)
VALUES
  (
    '11111111-1111-4111-8111-111111111111',
    'Proyektor Epson',
    'Elektronik',
    'HIMA Teknologi Informasi',
    'Baik',
    'Proyektor Epson EB-X500, 3000 lumen, kabel HDMI, dan remote.',
    'Tersedia',
    @waktu_seed, @waktu_seed, 0
  ),
  (
    '22222222-2222-4222-8222-222222222222',
    'Kamera Sony A6000',
    'Elektronik',
    'UKM Fotografi',
    'Baik',
    'Kamera mirrorless 24 MP dengan lensa kit 16-50 mm dan tas.',
    'Tersedia',
    @waktu_seed, @waktu_seed, 0
  ),
  (
    '33333333-3333-4333-8333-333333333333',
    'Sound System Portable',
    'Elektronik',
    'UKM Musik',
    'Cukup',
    'Speaker aktif 12 inci, microphone wireless, dan kabel daya.',
    'Tersedia',
    @waktu_seed, @waktu_seed, 0
  ),
  (
    '44444444-4444-4444-8444-444444444444',
    'Ruang Sekretariat HIMA',
    'Ruangan',
    'HIMA Teknologi Informasi',
    'Baik',
    'Ruang rapat ber-AC untuk 12 orang, meja, kursi, dan proyektor.',
    'Tersedia',
    @waktu_seed, @waktu_seed, 0
  );