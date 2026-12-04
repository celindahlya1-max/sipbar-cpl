# SIPBAR CPL - REST API (Express + MySQL)

Server ini menjadi sumber data bersama untuk aplikasi Flutter SIPBAR CPL.
Aplikasi **tidak** terhubung langsung ke MySQL; semua akses lewat REST API.

## 1. Prasyarat

- Node.js 18 atau lebih baru (di mesin ini: Node 26).
- MySQL/MariaDB. Di mesin ini tersedia lewat XAMPP di `C:\xampp\mysql`.
- Port default: **3306** (MySQL) dan **3000** (API).

## 2. Impor schema

Jalankan MySQL lebih dulu (XAMPP Control Panel -> Start MySQL, atau
`C:\xampp\mysql_start.bat`).

### Lewat phpMyAdmin

1. Buka `http://localhost/phpmyadmin`.
2. Tab **Import**, pilih `server/schema.sql`, lalu **Go**.
3. Database `sipbar_cpl` dibuat otomatis beserta 4 barang contoh.

### Lewat terminal (PowerShell)

```powershell
C:\xampp\mysql\bin\mysql.exe -u root < C:\sipbar_cpl\server\schema.sql
```

> **Peringatan:** `schema.sql` menghapus tabel `peminjaman` dan `barang`
> sebelum membuat ulang. Impor ulang akan mengosongkan data. Cocok untuk
> demo, jangan dijalankan di database produksi.

Data contoh memakai id tetap:

| id | nama |
|---|---|
| `11111111-1111-4111-8111-111111111111` | Proyektor Epson |
| `22222222-2222-4222-8222-222222222222` | Kamera Sony A6000 |
| `33333333-3333-4333-8333-333333333333` | Sound System Portable |
| `44444444-4444-4444-8444-444444444444` | Ruang Sekretariat HIMA |

## 3. Konfigurasi `.env`

```powershell
Copy-Item C:\sipbar_cpl\server\.env.example C:\sipbar_cpl\server\.env
```

Isi default untuk XAMPP:

```dotenv
PORT=3000
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=root
DB_PASSWORD=
DB_NAME=sipbar_cpl
DB_CONNECTION_LIMIT=10
```

Jika `root` memakai password, isi `DB_PASSWORD`. File `.env` tidak boleh
di-commit (sudah masuk `.gitignore`).

## 4. Install dan jalankan

```powershell
cd C:\sipbar_cpl\server
npm install
npm start
```

Untuk mode development (restart otomatis saat file diubah):

```powershell
npm run dev
```

Output yang benar:

```text
[SIPBAR] MySQL terhubung: sipbar_cpl (zona +00:00)
[SIPBAR] REST API berjalan di http://localhost:3000
[SIPBAR] Emulator Android memakai http://10.0.2.2:3000
```

## 5. Alamat server dari aplikasi

| Perangkat | Base URL |
|---|---|
| Android emulator | `http://10.0.2.2:3000` |
| Perangkat fisik (Wi-Fi sama) | `http://IP-KOMPUTER:3000` |

Untuk perangkat fisik, jalankan Flutter dengan:

```powershell
flutter run --dart-define=SIPBAR_API_BASE_URL=http://192.168.1.10:3000
```

Pastikan Windows Firewall mengizinkan Node.js pada port 3000.

## 6. Endpoint

| Method | Path | Keterangan |
|---|---|---|
| GET | `/health` | Cek koneksi database dan zona waktu |
| GET | `/barang?since=ISO` | Barang yang berubah sejak `since` (termasuk `isDeleted=1`) |
| POST | `/barang` | Upsert barang (`INSERT ... ON DUPLICATE KEY UPDATE`) |
| PUT | `/barang/:id` | Ubah barang (boleh parsial) |
| DELETE | `/barang/:id` | Soft delete (`isDeleted=1`) |
| GET | `/peminjaman?since=ISO` | Peminjaman yang berubah sejak `since` |
| POST | `/peminjaman` | Upsert + cek bentrok dalam transaksi |
| PUT | `/peminjaman/:id` | Ubah data/status (cek bentrok saat disetujui) |
| DELETE | `/peminjaman/:id` | Soft delete |

Catatan:

- `updatedAt` selalu diisi server dengan `NOW(3)`, dalam UTC.
- Semua respons memakai JSON dan kode HTTP yang sesuai.
- Status peminjaman: `menunggu`, `disetujui`, `dipinjam`, `dikembalikan`,
  `ditolak`, `dibatalkan`, `bentrok`.
- Pembatalan oleh peminjam memakai `PUT /peminjaman/:id` dengan
  `{"status":"dibatalkan"}`. `DELETE` dipakai untuk menghapus data
  (soft delete), bukan pembatalan.
- `alasanPenolakan` (opsional, maksimal 255 karakter) disimpan untuk
  keputusan `ditolak` atau `dibatalkan`.
- `POST /peminjaman` yang bentrok membalas **409**:

  ```json
  {
    "error": "bentrok",
    "message": "Jadwal bentrok dengan peminjaman lain"
  }
  ```

- Header `X-Server-Time` pada GET dipakai aplikasi sebagai `lastSync`.

## 7. Uji cepat dengan curl (PowerShell)

```powershell
curl.exe -s http://127.0.0.1:3000/health

curl.exe -s http://127.0.0.1:3000/barang

curl.exe -s -X POST http://127.0.0.1:3000/barang `
  -H "Content-Type: application/json" `
  -d '{"id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","nama":"Tripod Kamera","kategori":"Perlengkapan","organisasi":"UKM Fotografi","kondisi":"Baik","deskripsi":"Tripod aluminium","status":"Tersedia"}'

curl.exe -s -X PUT http://127.0.0.1:3000/barang/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa `
  -H "Content-Type: application/json" `
  -d '{"status":"Dipinjam"}'

curl.exe -s -X DELETE http://127.0.0.1:3000/barang/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa
```

Contoh pengajuan dan uji bentrok:

```powershell
curl.exe -s -X POST http://127.0.0.1:3000/peminjaman `
  -H "Content-Type: application/json" `
  -d '{"id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","barangId":"11111111-1111-4111-8111-111111111111","barangNama":"Proyektor Epson","peminjamNama":"Rina","peminjamNim":"23100001","organisasi":"HIMA TI","keperluan":"Rapat","tanggalPinjam":"2026-12-10","tanggalKembali":"2026-12-12","status":"disetujui"}'

# Harus 409 karena tanggalnya beririsan:
curl.exe -s -X POST http://127.0.0.1:3000/peminjaman `
  -H "Content-Type: application/json" `
  -d '{"id":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","barangId":"11111111-1111-4111-8111-111111111111","barangNama":"Proyektor Epson","peminjamNama":"Budi","peminjamNim":"23100002","organisasi":"HIMA TI","keperluan":"Seminar","tanggalPinjam":"2026-12-11","tanggalKembali":"2026-12-13","status":"disetujui"}'
```

Gunakan `-i` untuk melihat kode HTTP dan header `X-Server-Time`.

## 8. Troubleshooting

| Gejala | Penyebab / solusi |
|---|---|
| `Gagal terhubung ke MySQL` | MySQL belum berjalan, atau `.env` salah |
| `ECONNREFUSED 3306` | XAMPP MySQL belum Start |
| `ER_BAD_DB_ERROR` | Schema belum diimpor |
| Emulator tidak bisa connect | Pastikan memakai `10.0.2.2`, bukan `localhost` |
| Perangkat fisik tidak bisa connect | Gunakan IP LAN komputer + `--dart-define`, cek firewall |
| Error `ER_NO_REFERENCED_ROW_2` | `barangId` pada peminjaman tidak ada di tabel barang |

## 9. Keamanan untuk laporan

- Prepared statement dipakai di semua query untuk mencegah SQL injection.
- Untuk demo kampus, API belum memakai autentikasi/token. Jika fitur bonus
  autentikasi dikerjakan, tambahkan middleware token dan tabel `users`.
- Jalankan di jaringan lokal, bukan internet publik.