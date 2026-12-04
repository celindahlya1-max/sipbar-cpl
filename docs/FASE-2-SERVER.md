# SIPBAR CPL - Tahap (a): Server REST + MySQL

Dokumen ini mencatat implementasi dan **bukti pengujian nyata** tahap (a).
Pengujian dijalankan pada 3 Desember 2026 di mesin pengembang.

## 1. Ruang lingkup

| Sudah jadi | Belum |
|---|---|
| Express + schema MySQL + 4 barang seed | Migrasi aplikasi ke Hive (tahap b) |
| CRUD barang & peminjaman + soft delete | Sinkronisasi offline-first (tahap c) |
| Cek bentrok `FOR UPDATE` + HTTP 409 | Layar/form baru (tahap f) |
| Validasi input + prepared statement | Autentikasi API (bonus, belum diminta) |
| README server + konfigurasi Android | |

## 2. File

| File | Isi |
|---|---|
| `server/schema.sql` | Database `sipbar_cpl`, tabel `barang`, `peminjaman`, index, FK, 4 seed |
| `server/index.js` | REST API, pool mysql2, validasi, transaksi bentrok, error handler |
| `server/package.json` | Dependensi express, mysql2, cors, dotenv |
| `server/.env.example` | Template konfigurasi |
| `server/README.md` | Cara impor, menjalankan, endpoint, curl, troubleshooting |
| `lib/core/config.dart` | `AppConfig.baseUrl` (default `10.0.2.2:3000`) |
| `android/app/src/main/AndroidManifest.xml` | Izin INTERNET, ACCESS_NETWORK_STATE, cleartext demo |
| `README.md` | Panduan menjalankan di Android Studio + HP fisik |

## 3. Keputusan teknis

1. **UTC**: setiap koneksi menjalankan `SET time_zone = '+00:00'`, mysql2
   memakai `timezone: 'Z'`. `NOW(3)` dan ISO 8601 konsisten.
2. **`updatedAt` server**: semua INSERT/UPDATE memakai `NOW(3)`; nilai dari
   klien diabaikan.
3. **`since`**: ISO dari klien dinormalisasi ke `YYYY-MM-DD HH:mm:ss.SSS`
   sebelum dibandingkan dengan `updatedAt`.
4. **`lastSync`**: respons GET menyertakan header `X-Server-Time`.
5. **Bentrok**: `SELECT ... FOR UPDATE` di dalam transaksi, syarat
   `status IN ('disetujui','dipinjam')`, `isDeleted = 0`, dan rentang tanggal
   beririsan. POST selalu memeriksa; PUT memeriksa saat status mengunci.
6. **Soft delete**: DELETE hanya mengisi `isDeleted = 1` dan `updatedAt`.
   GET `since` tetap mengembalikan baris terhapus agar klien menghapus cache.
7. **PUT parsial**: field yang tidak dikirim memakai nilai lama.
8. **Pembatalan**: status `dibatalkan` disediakan agar sesuai model Flutter.
   `DELETE` tetap soft delete untuk penghapusan data, bukan pembatalan.
9. **`alasanPenolakan`**: kolom `VARCHAR(255) NULL`, dikirim/divalidasi API
   dan dipetakan sebagai `null` bila tidak ada. Ini melengkapi field yang
   sudah ada di `Peminjaman` Flutter.

## 4. Hasil pengujian

Lingkungan: Windows, Node 26.13.0, MySQL/MariaDB XAMPP 10.4.32,
Flutter 3.47.3. MySQL dijalankan dari `C:\xampp\mysql\bin\mysqld.exe`,
schema diimpor lewat stdin client `mysql.exe`.

| Uji | Perintah ringkas | Hasil |
|---|---|---|
| Health + zona waktu | `GET /health` | 200, `sipbar_cpl`, zona `+00:00` |
| Daftar seed | `GET /barang` | 200, 4 barang, timestamp UTC |
| Tambah barang | `POST /barang` id `aaaa...` | 200, `createdAt` klien dipertahankan |
| Ubah parsial | `PUT /barang/:id` `{"status":"Dipinjam"}` | 200, status berubah |
| Filter since | `GET /barang?since=...` | 200, hanya baris berubah |
| Soft delete barang | `DELETE /barang/:id` | 200, `isDeleted=true` pada GET |
| Pengajuan disetujui | `POST /peminjaman` 10-12 Des | 200 |
| Bentrok POST | `POST /peminjaman` 11-13 Des | **409** + pesan bentrok |
| Non-bentrok | `POST /peminjaman` 20-22 Des | 200 |
| PUT jadi disetujui (bentrok) | `PUT /peminjaman/:id` 11-12 Des | **409** |
| PUT jadi disetujui (aman) | `PUT /peminjaman/:id` 27-28 Des | 200 |
| Soft delete peminjaman | `DELETE /peminjaman/:id` | 200, `isDeleted=true` |
| Filter since peminjaman | `GET /peminjaman?since=...` | 200, 3 baris termasuk terhapus |
| Validasi nama | `POST /barang` tanpa nama | 400 "nama wajib diisi." |
| Validasi since | `GET /barang?since=bukan-tanggal` | 400 |
| Validasi UUID | `PUT /barang/bukan-uuid` | 400 |
| Tanggal terbalik | `POST /peminjaman` kembali < pinjam | 400 |
| Barang tidak ada | `POST /peminjaman` barangId palsu | 400 |
| Alasan penolakan | `POST /peminjaman` status `ditolak` + `alasanPenolakan` | 200, field tersimpan |
| Pembatalan | `PUT /peminjaman/:id` status `dibatalkan` | 200, status & alasan berubah |
| Regresi bentrok | Ulang uji 10-12 vs 11-13 Jan | **409** |

Setelah pengujian, data uji dihapus fisik dari database. Kondisi akhir:
**4 barang seed, 0 peminjaman**.

## 5. Catatan untuk laporan

- Prepared statement dipakai di seluruh query (`?`), tidak ada string
  interpolation nilai pengguna ke SQL.
- Respons 409 dibuat di dalam transaksi setelah `rollback`, sehingga tidak ada
  baris setengah jadi.
- API belum memakai autentikasi; ini sesuai keputusan bahwa bonus G hanya
  dikerjakan bila diminta.
- `usesCleartextTraffic` hanya untuk demo HTTP lokal. Produksi harus HTTPS.
- Schema bersifat destruktif (DROP TABLE) agar impor ulang deterministik.
  Jangan dijalankan pada database berisi data nyata.

## 6. Perintah reproduksi

```powershell
# MySQL
C:\xampp\mysql_start.bat

# Impor schema (dari root proyek)
Start-Process -FilePath 'C:\xampp\mysql\bin\mysql.exe' `
  -ArgumentList '-uroot','--default-character-set=utf8mb4' `
  -RedirectStandardInput 'C:\sipbar_cpl\server\schema.sql' -Wait -NoNewWindow

# API
cd C:\sipbar_cpl\server
npm install
npm start

# Verifikasi
curl.exe http://127.0.0.1:3000/health
curl.exe http://127.0.0.1:3000/barang
```

## 7. Verifikasi Flutter & Android

> Catatan historis: bagian ini direkam **sebelum** tahap (b). Setelah migrasi
> Hive, hasil verifikasi terbaru ada di `docs/FASE-3-HIVE.md`.

Setelah server selesai, aplikasi Flutter yang masih memakai SQLite juga
diverifikasi agar tidak ada regresi:

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze --no-pub` | **No issues found!** (8,3 detik) |
| `flutter test --no-pub` | **35 test lulus** (24 detik) |
| `flutter build apk --debug --no-pub` | **Berhasil**, `build/app/outputs/flutter-apk/app-debug.apk` (Gradle 323 detik) |
| Install + launch di emulator `Pixel_8` | **Berhasil**, layar login tampil |

Catatan runtime:

- Firebase belum dikonfigurasi, jadi aplikasi menampilkan kartu **Mode lokal**
  dan memakai SQLite. Ini perilaku yang diharapkan sampai tahap (b).
- Saat cold boot, System UI emulator sempat menampilkan "System UI isn't
  responding". Dialog ditutup dengan **Wait**, lalu aplikasi tampil normal.
  Ini masalah performa emulator, bukan aplikasi. Jika berulang, lakukan
  **Cold Boot Now** dari Device Manager.

![Layar login SIPBAR CPL di emulator](bukti-login-android.png)

## 8. Tahap (b): migrasi Hive + API client

Rencana ini sudah dikerjakan:

1. `sqflite`/Firebase diganti `hive_ce` + `hive_ce_flutter` **2.3.4**.
2. `hive_service.dart` dibuat dengan box `barang`, `peminjaman`, `users`,
   dan `meta`.
3. `api_service.dart` dibuat (timeout 10 detik, pemetaan 409/jaringan).
4. `toApiJson/fromApiJson` ditambahkan pada model.
5. Service SQLite dan test-nya dihapus; test Hive/API menggantikannya.

Detail hasil, keputusan, dan bukti pengujian: **`docs/FASE-3-HIVE.md`**.