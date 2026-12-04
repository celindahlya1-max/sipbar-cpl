# SIPBAR CPL — FASE 1: Fondasi Aplikasi

Dokumen ini mencatat keputusan teknis, kontrak lapisan, dan bukti verifikasi
untuk fase fondasi. Fase berikutnya (inventaris, pengajuan, sinkronisasi)
harus mengikuti kontrak yang sudah ditetapkan di sini.

## 1. Ruang lingkup fase ini

| Sudah jadi | Belum (fase berikutnya) |
|---|---|
| Struktur folder `domain / data / ui / routing` | CRUD barang (FASE 2) |
| Tema Material 3 + token warna & spacing | Pengajuan + riwayat peminjaman (FASE 3) |
| Router `go_router` + guard peran | Validasi bentrok jadwal server-side (FASE 3/4) |
| SQLite: skema v1, seed akun demo | Sinkronisasi Firestore + `SyncManager` (FASE 4) |
| Login lokal + sesi persist | Dashboard statistik & grafik (FASE 5) |
| Beranda daftar barang (baca dari SQLite) | Pengingat jatuh tempo (FASE 5) |

## 2. Keputusan yang dikunci

| Aspek | Keputusan | Alasan |
|---|---|---|
| Autentikasi | Lokal: tabel `users`, `passwordHash` = SHA-256(`nim::sandi`) | Aplikasi tetap jalan & bisa didemokan tanpa konfigurasi Firebase |
| Sumber baca | Selalu dari SQLite | Offline-first: tampilan tidak menunggu jaringan |
| Sesi | JSON di tabel `meta`, key `sesi_aktif` | Tanpa tabel tambahan; pulih otomatis saat aplikasi dibuka |
| State | Riverpod 3 (`AsyncNotifier` + `.when()`) | `setState` hanya untuk state lokal form (visibilitas sandi) |
| Tanggal | Teks ISO `yyyy-MM-dd` | Perbandingan jadwal cukup leksikografis; aman lintas zona waktu |
| Nominal boolean SQLite | `INTEGER` 0/1 | Batasan SQLite tidak punya tipe boolean |
| Hapus data | Soft delete (`isDeleted = 1`) | Perangkat offline tidak bisa langsung menghapus dokumen di server |
| Warna/ukuran | `AppColors` + `AppSpacing` + `AppTheme` | Widget tidak boleh hardcode `Color(0x...)` |

## 3. Kontrak lapisan

```
Screen (ConsumerWidget)
   │  ref.watch(...)
   ▼
ViewModel (AsyncNotifier)  ──> SipbarRepository (abstract)
                                     │
                                     ▼
                        SipbarRepositoryHybridImpl
                                     │
                                     ▼
                        SipbarDatabaseService (SQLite)
```

`SipbarRepository` sengaja tidak berubah saat sinkronisasi Firestore masuk:
implementasi hybrid hanya ditambah jalur tulis ke cloud.

## 4. Skema database (v1)

Tabel: `barang`, `peminjaman`, `users`, `meta` + 7 indeks.

- `barang.isSynced` / `peminjaman.isSynced`: 0 = belum dikirim ke Firestore.
- `barang.isDeleted` / `peminjaman.isDeleted`: soft delete.
- `peminjaman.barangNama`: salinan nama barang agar riwayat tidak rusak saat
  barang di-rename atau dihapus.
- `users.email` boleh kosong; login menerima NIM **atau** email.

Migrasi versi berikutnya ditulis di `_onUpgrade`, bukan dengan menghapus
database, supaya data demo di perangkat tidak hilang saat aplikasi di-update.

## 5. Route & guard

| Path | Nama | Akses |
|---|---|---|
| `/` | `splash` | semua (menunggu sesi dibaca) |
| `/login` | `login` | belum login (sudah login → dialihkan) |
| `/beranda` | `beranda` | login, peran peminjam |
| `/dashboard` | `dashboard` | login, peran pengelola |

Guard dipusatkan di `routerProvider` (`redirect`). Peminjam yang membuka
`/dashboard` dikembalikan ke `/beranda`.

## 6. Akun demo (diseed saat database pertama kali dibuat)

| Peran | NIM | Email | Kata sandi |
|---|---|---|---|
| Peminjam | `23100001` | rina@student.polnes.ac.id | `sipbar123` |
| Pengelola | `23100002` | budi@student.polnes.ac.id | `sipbar123` |

Akun ini hanya untuk demo. Jangan dipakai pada data nyata.

## 7. Bukti verifikasi (dijalankan di mesin pengembang)

| Perintah | Hasil |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | 35 test lulus |
| `flutter test test/data/sipbar_database_service_test.dart` | Skema 4 tabel, seed akun, login sukses/gagal, logout, daftar kosong — semua lulus memakai SQLite nyata (FFI) |

Test yang tersedia:

- `test/core/date_helper_test.dart` — format & validasi tanggal.
- `test/core/password_hasher_test.dart` — hash deterministik & verifikasi sandi.
- `test/domain/barang_test.dart` — pemetaan SQLite/Firestore + fallback enum.
- `test/domain/peminjaman_test.dart` — 7 status, tanggal, aturan status.
- `test/data/sipbar_database_service_test.dart` — integrasi SQLite.
- `test/ui/app_navigation_test.dart` — guard router: belum login, peminjam,
  pengelola, dan kartu barang.

## 8. Batasan yang harus ditulis di laporan

1. `passwordHash` memakai SHA-256 + salt (bukan bcrypt/argon2). Memadai untuk
   demo kampus, **tidak** untuk produksi.
2. Login lokal berarti Firestore (saat diaktifkan) belum punya identitas
   pengguna terverifikasi; aturan keamanan Firestore harus dibatasi untuk demo.
3. Mode lokal aktif selama `google-services.json` belum dipasang; aplikasi
   menampilkan keterangan "Mode lokal" di layar login.
4. Untuk menjalankan di perangkat, toolchain Android harus lengkap
   (`cmdline-tools` + lisensi SDK diterima).

## 9. Rencana FASE 2 (inventaris)

- `saveBarang` + `softDeleteBarang` di repository (tulis `isSynced = 0`).
- Form tambah/ubah barang + validasi (nama wajib, organisasi wajib).
- Pencarian & filter kategori di beranda (parameter sudah disiapkan di
  `getDaftarBarang`).
- Halaman detail barang `/barang/:id`.