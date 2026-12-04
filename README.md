<p align="center">
  <img src="docs/logo-sipbar.jpg" width="160" alt="Logo SIPBAR CPL">
</p>

# SIPBAR CPL

Sistem Peminjaman Barang untuk UKM/HIMA. Aplikasi Flutter (Android, Material 3)
dengan pendekatan **offline-first**: data dibaca dari penyimpanan lokal dan
disinkronkan ke server MySQL melalui REST API.

## Status pengerjaan

| Tahap | Isi | Status |
|---|---|---|
| Fase 1 | Tema, routing, login lokal, beranda baca data | selesai |
| (a) | Server Express + schema MySQL + uji curl | **selesai** |
| (b) | Migrasi data layer ke Hive + API client | **selesai** |
| (c) | Repository hybrid + sinkronisasi push/pull | **selesai** |
| (d+e) | Rute lengkap, font Inter, logo, ikon launcher, splash | **selesai** |
| (f+g+h) | CRUD barang/peminjaman, filter peran, aksesibilitas | **selesai** |
| Rilis | Analisis statis, 55 test, APK release, uji emulator | **selesai** |
| Demo | 4 barang contoh otomatis tersedia tanpa server | **selesai** |

> Aplikasi membaca data dari cache **Hive** sehingga login dan beranda tetap
> berjalan tanpa internet. Perubahan lokal dikirim saat sinkronisasi; konflik
> jadwal ditandai `bentrok` agar pengelola dapat memeriksanya.

**Verifikasi terakhir:** `flutter analyze` bersih, **55 test lulus**, APK release
berhasil dibangun. Login demo langsung menampilkan **4 barang contoh** meski
server belum berjalan, dan sesi tetap tersimpan setelah aplikasi dibuka ulang.
Bukti: `docs/bukti-logo-login.png`, `docs/bukti-logo-beranda.png`,
`docs/bukti-seed-barang.png`, `docs/bukti-seed-peminjaman.png`, dan
`docs/FASE-3-HIVE.md`.

## Akses cepat

- **Repository:** <https://github.com/celindahlya1-max/sipbar-cpl>
- **Unduh APK demo:** [SIPBAR-CPL-v1.1.0.apk](https://github.com/celindahlya1-max/sipbar-cpl/releases/download/v1.1.0/SIPBAR-CPL-v1.1.0.apk)
- **Clone repository:**

  ```powershell
  git clone https://github.com/celindahlya1-max/sipbar-cpl.git
  cd sipbar-cpl
  flutter pub get
  ```

> APK pada halaman Releases memakai alamat API emulator
> `http://10.0.2.2:3000` dan ditandatangani dengan debug key. APK tersebut cocok
> untuk demo di emulator. Untuk HP fisik, bangun ulang dengan
> `--dart-define=SIPBAR_API_BASE_URL=http://IP-KOMPUTER:3000` seperti pada
> bagian **Perangkat fisik (HP)**. Untuk produksi, gunakan HTTPS dan release
> signing tersendiri.

## Struktur penting

```text
lib/
  core/            config API + util
  domain/models/   Barang, Peminjaman, Session
  data/            services, repositories, providers
  routing/         app_router.dart (go_router)
  ui/              tema, widget, layar per fitur
server/            Express + MySQL (schema.sql, index.js, README.md)
docs/              catatan keputusan dan bukti pengujian
```

## 1. Menjalankan server

Panduan lengkap: **`server/README.md`**.

```powershell
# 1. Nyalakan MySQL XAMPP (Control Panel -> Start MySQL)
# 2. Impor schema (sekali saja, menghapus tabel lama)
C:\xampp\mysql\bin\mysql.exe -u root < C:\sipbar_cpl\server\schema.sql

# 3. Install dependensi dan jalankan API
cd C:\sipbar_cpl\server
npm install
npm start
```

Cek cepat:

```powershell
curl.exe http://127.0.0.1:3000/health
curl.exe http://127.0.0.1:3000/barang
```

Alamat untuk emulator Android: **`http://10.0.2.2:3000`**.

## Logo dan ikon

Logo asli pengguna disimpan di `docs/logo-sipbar.jpg`. Aplikasi memakai
lambangnya tanpa tulisan agar tetap terbaca pada ukuran kecil:

- `assets/images/logo_sipbar.png` — lambang transparan 1024x1024 untuk login,
  splash Flutter, header beranda, dan profil.
- `android/app/src/main/res/mipmap-*/ic_launcher.png` — ikon launcher legacy.
- `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` +
  `ic_launcher_foreground.png` — adaptive icon Android 8+.
- `android/app/src/main/res/drawable-nodpi/launch_logo.png` — splash native.
- `android/app/src/main/res/values-v31/styles.xml` — splash Android 12.

Tulisan **SIPBAR CPL** ditampilkan sebagai teks di samping logo, bukan bagian
dari aset, supaya konsisten dengan tipografi Inter aplikasi.

## 2. Menjalankan aplikasi di Android Studio

### Persiapan sekali

1. Buka **Android Studio**.
2. Pastikan Flutter SDK terpasang:
   - **File > Settings > Languages & Frameworks > Flutter**
   - Flutter SDK path: lokasi SDK Anda (cek dengan `flutter doctor -v`).
   - JDK: gunakan **Embedded JDK** bawaan Android Studio.
3. Buka proyek: **File > Open** -> `C:\sipbar_cpl`.
4. Tunggu Gradle sync selesai. Jika perlu:
   ```powershell
   flutter pub get
   ```
5. Siapkan emulator:
   - **Tools > Device Manager**; di mesin ini sudah ada AVD **Pixel_8**,
     cukup klik **Start**.
   - Bila belum ada: **Create Virtual Device** -> Pixel API 34/35 ->
     **Finish**, lalu **Start**.
   - Cek dari terminal: `flutter devices`.

### Menjalankan

1. Pastikan MySQL **dan** server `npm start` sudah berjalan.
2. Di toolbar Android Studio, pilih perangkat **emulator**.
3. Pilih konfigurasi run `main.dart` (folder `lib/`).
4. Klik **Run** (Shift+F10).

Emulator otomatis memakai `http://10.0.2.2:3000` (default `lib/core/config.dart`).

### Perangkat fisik (HP)

1. HP dan komputer harus di Wi-Fi yang sama.
2. Aktifkan **Developer options > USB debugging**, sambungkan kabel.
3. Cari IP komputer:
   ```powershell
   ipconfig
   ```
   Contoh: `192.168.1.10`.
4. **Run > Edit Configurations > Additional run args**:
   ```text
   --dart-define=SIPBAR_API_BASE_URL=http://192.168.1.10:3000
   ```
5. Izinkan Node.js di Windows Firewall saat muncul dialog.

### Akun demo aplikasi

| Peran | NIM | Kata sandi |
|---|---|---|
| Peminjam | `23100001` | `sipbar123` |
| Pengelola | `23100002` | `sipbar123` |

### Barang contoh untuk demo

Saat aplikasi pertama kali dibuka, **4 barang contoh** otomatis ditanam ke cache
Hive sehingga demo peminjaman bisa langsung dilakukan walau server belum
berjalan. Data ini hanya ditanam **sekali per perangkat** (dijaga penanda
`seed_barang_v1` pada box `meta`), jadi barang yang sengaja dihapus pengguna
tidak muncul kembali.

| Nama | Kategori | Organisasi | Status |
|---|---|---|---|
| Proyektor Epson | Elektronik | HIMA Teknologi Informasi | Tersedia |
| Kamera Sony A6000 | Elektronik | UKM Fotografi | Tersedia |
| Sound System Portable | Elektronik | UKM Musik | Tersedia |
| Ruang Sekretariat HIMA | Ruangan | HIMA Teknologi Informasi | Tersedia |

Id barang contoh sama dengan `server/schema.sql`, sehingga sinkronisasi pertama
menggabungkan data (tanpa duplikat). Barang contoh bertanda `isSynced: false`
dan dikirim ke server lebih dulu sebelum peminjaman, agar foreign key
`barangId` di server terpenuhi.

Contoh alur demo peminjaman tanpa server:

1. Login `23100001` / `sipbar123`.
2. Beranda menampilkan 4 barang contoh.
3. Pilih salah satu barang, lalu ajukan peminjaman (tanggal mulai hari ini atau
   setelahnya).
4. Pengajuan muncul di daftar peminjaman dengan status `menunggu` dan penanda
   belum sinkron.
5. Login sebagai pengelola `23100002` untuk menyetujui atau menolak pengajuan.

## 3. Perintah harian

```powershell
flutter pub get       # setelah mengubah pubspec.yaml
flutter analyze       # cek error/warning
flutter test          # unit + widget test
flutter run           # jalankan ke perangkat/emulator
flutter clean         # bila build Gradle bermasalah
```

## 4. Troubleshooting cepat

| Gejala | Solusi |
|---|---|
| `flutter` tidak dikenali | Tambahkan `flutter\bin` ke PATH |
| Emulator tidak muncul | Start dari Device Manager, cek `flutter devices` |
| Aplikasi tidak bisa connect API | Pastikan server berjalan dan memakai `10.0.2.2` |
| HP fisik tidak connect | Pakai IP LAN + `--dart-define`, cek firewall |
| Gradle gagal | `flutter clean` lalu Run ulang; pastikan JDK 17+ |
| `System UI isn't responding` | Dialog emulator: klik **Wait**; bila berulang pakai **Cold Boot Now** |
| `Gagal terhubung ke MySQL` | Nyalakan XAMPP MySQL, cek `server/.env` |

## 5. Dokumen

- `server/README.md` - endpoint, cara impor schema, contoh curl.
- `docs/FASE-1-FONDASI.md` - keputusan Fase 1.
- `docs/FASE-2-SERVER.md` - bukti pengujian tahap (a).
- `docs/FASE-3-HIVE.md` - migrasi Hive + API client tahap (b).
- `docs/logo-sipbar.jpg` - logo asli untuk keperluan dokumentasi.
- `docs/bukti-logo-login.png` - login dengan logo baru.
- `docs/bukti-logo-beranda.png` - beranda, sinkronisasi, dan stok dari server.
