# FASE 3 — Migrasi Data Layer ke Hive + API Client

Status: **selesai** (tahap b). Lanjutan dari `docs/FASE-2-SERVER.md`.
Tahap sinkronisasi, CRUD, dan branding setelah dokumen ini juga sudah selesai;
status terkini ada di `README.md`.

## 1. Ruang lingkup

Tahap (b) memindahkan cache lokal aplikasi dari SQLite/Firebase ke **Hive CE**,
lalu menyiapkan client REST untuk server Express/MySQL. Sinkronisasi otomatis
(push/pull, `lastSync`, indikator sinkron) **belum** diaktifkan; itu tahap (c).

## 2. Keputusan teknis

| Keputusan | Alasan |
|---|---|
| `hive_ce: ^2.16.0` (resolved **2.24.0**) | API Hive modern, tanpa codegen untuk kebutuhan saat ini |
| `hive_ce_flutter` **2.3.4** exact | Versi 2.4+ menarik toolchain native tambahan; 2.3.4 cukup untuk Android |
| `http: ^1.6.0` (resolved **1.6.0**) | Client resmi Dart, mudah diuji dengan `MockClient` |
| Hapus `firebase_core`, `cloud_firestore`, `sqflite`, `sqflite_common_ffi`, `path` | Tidak ada lagi pemakaian di kode |
| Box `barang`, `peminjaman`, `users`, `meta` | Memisahkan entitas, akun demo, dan metadata sesi/sinkronisasi |
| Map primitif, tanpa adapter/codegen | Dataset kecil; filter/sort dilakukan di memori |
| Tidak ada migrator SQLite → Hive | Belum ada UI tambah barang/peminjaman; SQLite lama hanya berisi sesi + akun demo. Pengguna cukup login ulang. |
| Login demo tetap NIM/email + kata sandi | Kontrak `SipbarRepository.login` dan layar login belum diubah pada tahap ini |

## 3. Perubahan kode

- `lib/data/services/hive_service.dart` (baru)
  - `init()`, `close()`, seed 2 akun demo, `loginLokal`, `simpanSesi`,
    `ambilSesi`, `hapusSesi`.
  - CRUD cache barang/peminjaman, filter keyword/kategori, hitung pending.
  - Metadata `last_sync_barang` dan `last_sync_peminjaman` (UTC).
- `lib/data/services/api_service.dart` (baru)
  - `health`, GET/POST/PUT/DELETE barang & peminjaman, parameter `since`.
  - Timeout **10 detik**, parsing `X-Server-Time`, `ApiException` khusus 409.
- `lib/main.dart`
  - `Hive.initFlutter()` + `HiveService.init()` sebelum `runApp`; Firebase
    dihapus.
- `lib/data/providers.dart`
  - `hiveServiceProvider` (di-override dari `main.dart`) dan
    `apiServiceProvider` untuk tahap (c).
- `lib/data/repositories/sipbar_repository_hybrid_impl.dart`
  - Memakai `HiveService`; `modeLokal` tetap `true` karena belum ada sync.
- `lib/domain/models/barang.dart`, `peminjaman.dart`
  - `toMap/fromMap` untuk Hive (boolean native).
  - `toApiJson/fromApiJson` untuk REST (enum Title Case untuk barang, status
    huruf kecil untuk peminjaman, tanggal `yyyy-MM-dd`).
- Service SQLite dan test lamanya dihapus. Test baru:
  `test/data/hive_service_test.dart`, `test/data/api_service_test.dart`.
- Teks UI login diperbarui: **Hive/penyimpanan perangkat**, bukan
  Firebase/SQLite.

## 4. Pemetaan data

| Field | Hive | REST API |
|---|---|---|
| Kategori | `elektronik` | `Elektronik` |
| Kondisi | `baik` | `Baik` |
| Status barang | `tersedia` | `Tersedia` |
| Status peminjaman | `menunggu`, `disetujui`, dst. | sama, huruf kecil |
| Tanggal pinjam/kembali | `yyyy-MM-dd` | `yyyy-MM-dd` |
| `createdAt/updatedAt` | ISO lokal | ISO UTC, dibaca kembali sebagai waktu lokal |
| `isSynced/isDeleted` | disimpan lokal | tidak dikirim; `isDeleted` hanya dibaca dari respons |

## 5. Verifikasi

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze --no-pub` | **No issues found!** (28,8 detik) |
| `flutter test --reporter expanded` | **48 test lulus** (15 detik) |
| Smoke `ApiService` ke server hidup | **health OK** (`sipbar_cpl`, zona `+00:00`), **4 barang**, **0 peminjaman** |
| `flutter build apk --debug --no-pub` | **Berhasil** (485 detik build pertama, 73,8 detik incremental), `build/app/outputs/flutter-apk/app-debug.apk` |
| Install APK di emulator `Pixel_8` | **Berhasil**, paket `id.ac.polnes.ti.sipbar_cpl` |
| Login demo `23100001 / sipbar123` | **Berhasil**, masuk beranda “Halo, Rina Peminjam” |
| Force-stop lalu buka ulang | **Sesi Hive dipulihkan**, langsung ke beranda |

Bukti screenshot:

- `docs/bukti-hive-login.png` — layar login dengan keterangan Hive.
- `docs/bukti-hive-beranda.png` — beranda setelah login akun demo.
- `docs/bukti-hive-sesi.png` — sesi tetap ada setelah aplikasi dibuka ulang.

Catatan build: build pertama tahap ini mengunduh **Android SDK Platform 35**
dan **CMake 3.22.1** karena toolchain native `path_provider`/JNI. Emulator
`Pixel_8` juga lambat saat cold start (Activity tampil sekitar 36 detik), tetapi
aplikasi berjalan normal setelahnya.

## 6. Batasan yang disengaja

- Beranda masih kosong karena data 4 barang di MySQL **belum ditarik**. Itu
  tugas sinkronisasi tahap (c).
- Login masih lokal (box `users`), belum memakai identitas dari server.
- `modeLokal` masih selalu `true`; indikator sinkronisasi belum ada.
- API client sudah siap, tetapi belum dipanggil oleh repository.

## 7. Tindak lanjut yang sudah selesai

1. Repository hybrid menarik `GET /barang` dan `GET /peminjaman` (termasuk
   `since` + `lastSync`), lalu menyimpannya ke Hive.
2. Push baris `isSynced = false` (POST/PUT/DELETE), termasuk penanganan 409
   menjadi status `bentrok` tanpa membuang data lokal.
3. Mode offline eksplisit dan indikator “belum tersinkron” di header.
4. CRUD barang/peminjaman, filter peran, form validasi, dan navigasi lengkap.
5. Logo SIPBAR CPL diterapkan ke login, splash, header, profil, ikon launcher
   adaptive, dan splash Android 12.

## 8. Pembaruan verifikasi rilis

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze --no-pub` | **No issues found!** |
| `flutter test --no-pub` | **55 test lulus** |
| `flutter build apk --release --no-pub` | **Berhasil** (versi 1.1.0+2), `build/app/outputs/flutter-apk/app-release.apk` |
| Install APK release di `Pixel_8` | **Berhasil** |
| Login demo + sinkronisasi | **Berhasil**, 4 barang tampil di beranda |
| Demo peminjaman tanpa server | **Berhasil**, 4 barang seed tampil dan pengajuan berstatus menunggu |
| Logo pada login, beranda, ikon, dan splash | **Berhasil** |

Bukti terbaru: `docs/bukti-logo-login.png`,
`docs/bukti-logo-beranda.png`, `docs/bukti-seed-barang.png`, dan
`docs/bukti-seed-peminjaman.png`.

## 9. Seed barang demo

`HiveService.init()` menanam **4 barang contoh** ke box `barang` bila box masih
kosong dan penanda `seed_barang_v1` belum ada. Seed memakai id yang sama dengan
`server/schema.sql`, ditandai `isSynced = false`, sehingga:

- beranda dan alur peminjaman bisa didemokan tanpa server;
- sinkronisasi pertama mengirim barang sebelum peminjaman (foreign key aman);
- barang yang sengaja dihapus pengguna tidak muncul lagi saat aplikasi dibuka.

Pengujian ada di `test/data/seed_barang_test.dart`: jumlah seed, tidak
terduplikasi setelah buka ulang, dan tidak kembali setelah box dikosongkan.