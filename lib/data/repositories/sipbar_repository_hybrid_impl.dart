import '../../core/utils/app_failure.dart';
import '../../core/utils/date_helper.dart';
import '../../domain/models/barang.dart';
import '../../domain/models/peminjaman.dart';
import '../../domain/models/session.dart';
import '../../domain/models/statistik_inventaris.dart';
import '../../domain/models/sync_outcome.dart';
import '../services/api_service.dart';
import '../services/hive_service.dart';
import 'sipbar_repository.dart';

/// Implementasi offline-first: Hive selalu menjadi sumber baca, REST API
/// dipakai untuk mengirim pending dan menarik perubahan.
///
/// Aturan penting:
/// - Data lokal yang belum tersinkron tidak pernah ditimpa hasil pull.
/// - Barang dikirim lebih dulu sebelum peminjaman agar foreign key server aman.
/// - HTTP 409 pada peminjaman menandai baris lokal sebagai `bentrok`, bukan
///   membuang pengajuan pengguna.
class SipbarRepositoryHybridImpl implements SipbarRepository {
  SipbarRepositoryHybridImpl({required this.hive, this.api});

  final HiveService hive;
  final ApiService? api;

  bool _modeLokal = true;

  @override
  bool get modeLokal => _modeLokal;

  // ---------------------------------------------------------------------------
  // Barang
  // ---------------------------------------------------------------------------

  @override
  Future<List<Barang>> getDaftarBarang({
    String keyword = '',
    KategoriBarang? kategori,
  }) {
    return hive.getDaftarBarang(keyword: keyword, kategori: kategori);
  }

  @override
  Future<Barang?> getBarangById(String id) => hive.getBarangById(id);

  @override
  Future<int> hitungBarang() => hive.hitungBarang();

  @override
  Future<StatistikInventaris> statistikInventaris() async {
    final List<Barang> barang = await hive.getSemuaBarang(
      termasukTerhapus: false,
    );
    final List<Peminjaman> peminjaman = await hive.getSemuaPeminjaman(
      termasukTerhapus: false,
    );
    int menunggu = 0;
    int disetujui = 0;
    int sedangDipinjam = 0;
    int terlambat = 0;
    for (final Peminjaman item in peminjaman) {
      if (item.status == StatusPeminjaman.menunggu) {
        menunggu++;
      } else if (item.status == StatusPeminjaman.disetujui) {
        disetujui++;
      } else if (item.status == StatusPeminjaman.dipinjam) {
        sedangDipinjam++;
        if (item.terlambat) {
          terlambat++;
        }
      }
    }
    return StatistikInventaris(
      totalBarang: barang.length,
      tersedia: barang
          .where((Barang item) => item.status == StatusBarang.tersedia)
          .length,
      dipinjam: barang
          .where((Barang item) => item.status == StatusBarang.dipinjam)
          .length,
      menunggu: menunggu,
      disetujui: disetujui,
      sedangDipinjam: sedangDipinjam,
      terlambat: terlambat,
      belumSinkron: await hive.jumlahBelumSinkron(),
    );
  }

  @override
  Future<void> simpanBarang(Barang barang) async {
    final String nama = barang.nama.trim();
    final String organisasi = barang.organisasi.trim();
    final String deskripsi = barang.deskripsi.trim();
    if (nama.length < 3) {
      throw const AppFailure('Nama barang minimal 3 karakter.');
    }
    if (nama.length > 100) {
      throw const AppFailure('Nama barang maksimal 100 karakter.');
    }
    if (organisasi.isEmpty) {
      throw const AppFailure('Organisasi pemilik wajib diisi.');
    }
    if (organisasi.length > 100) {
      throw const AppFailure('Organisasi maksimal 100 karakter.');
    }
    if (deskripsi.length > 500) {
      throw const AppFailure('Deskripsi maksimal 500 karakter.');
    }
    await hive.simpanBarang(
      barang.copyWith(
        nama: nama,
        organisasi: organisasi,
        deskripsi: deskripsi,
        updatedAt: DateTime.now(),
        isSynced: false,
        isDeleted: false,
      ),
    );
  }

  @override
  Future<void> hapusBarang(String id) async {
    final Barang? barang = await hive.getBarangById(id);
    if (barang == null) {
      throw const AppFailure('Barang tidak ditemukan.');
    }
    await hive.simpanBarang(
      barang.copyWith(
        isDeleted: true,
        isSynced: false,
        updatedAt: DateTime.now(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Peminjaman
  // ---------------------------------------------------------------------------

  @override
  Future<List<Peminjaman>> getDaftarPeminjaman({
    String? peminjamNim,
    String? barangId,
  }) {
    return hive.getDaftarPeminjaman(
      peminjamNim: peminjamNim,
      barangId: barangId,
    );
  }

  @override
  Future<Peminjaman?> getPeminjamanById(String id) {
    return hive.getPeminjamanById(id);
  }

  @override
  Future<bool> cekBentrok({
    required String barangId,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    String? kecualiId,
  }) async {
    final DateTime mulai = DateHelper.dateOnly(tanggalPinjam);
    final DateTime selesai = DateHelper.dateOnly(tanggalKembali);
    final List<Peminjaman> daftar = await hive.getSemuaPeminjaman(
      termasukTerhapus: false,
    );
    return daftar.any((Peminjaman item) {
      if (item.id == kecualiId ||
          item.barangId != barangId ||
          !item.status.mengunciJadwal) {
        return false;
      }
      final DateTime itemMulai = DateHelper.dateOnly(item.tanggalPinjam);
      final DateTime itemSelesai = DateHelper.dateOnly(item.tanggalKembali);
      return !mulai.isAfter(itemSelesai) && !selesai.isBefore(itemMulai);
    });
  }

  @override
  Future<void> simpanPeminjaman(Peminjaman peminjaman) async {
    final String keperluan = peminjaman.keperluan.trim();
    final String catatan = peminjaman.catatan.trim();
    final DateTime mulai = DateHelper.dateOnly(peminjaman.tanggalPinjam);
    final DateTime selesai = DateHelper.dateOnly(peminjaman.tanggalKembali);

    if (peminjaman.barangId.trim().isEmpty) {
      throw const AppFailure('Barang wajib dipilih.');
    }
    if (peminjaman.barangNama.trim().isEmpty) {
      throw const AppFailure('Nama barang wajib tersedia.');
    }
    if (peminjaman.peminjamNim.trim().isEmpty) {
      throw const AppFailure('NIM peminjam wajib tersedia.');
    }
    if (keperluan.length < 5) {
      throw const AppFailure('Keperluan minimal 5 karakter.');
    }
    if (keperluan.length > 500) {
      throw const AppFailure('Keperluan maksimal 500 karakter.');
    }
    if (catatan.length > 255) {
      throw const AppFailure('Catatan maksimal 255 karakter.');
    }
    if (selesai.isBefore(mulai)) {
      throw const AppFailure(
        'Tanggal kembali tidak boleh sebelum tanggal pinjam.',
      );
    }
    if (mulai.isBefore(DateHelper.today())) {
      throw const AppFailure('Tanggal pinjam tidak boleh di masa lalu.');
    }

    final Barang? barang = await hive.getBarangById(peminjaman.barangId);
    if (barang == null || barang.isDeleted) {
      throw const AppFailure('Barang tidak ditemukan atau sudah dihapus.');
    }

    await hive.simpanPeminjaman(
      peminjaman.copyWith(
        barangNama: barang.nama,
        keperluan: keperluan,
        catatan: catatan,
        status: peminjaman.status == StatusPeminjaman.bentrok
            ? StatusPeminjaman.menunggu
            : peminjaman.status,
        alasanPenolakan: peminjaman.status == StatusPeminjaman.bentrok
            ? null
            : peminjaman.alasanPenolakan,
        bersihkanAlasan: peminjaman.status == StatusPeminjaman.bentrok,
        updatedAt: DateTime.now(),
        isSynced: false,
        isDeleted: false,
      ),
    );
  }

  /// Menyesuaikan status barang setelah peminjaman diserahkan/dikembalikan.
  Future<void> _sinkronkanStatusBarang(
    Peminjaman peminjaman,
    StatusPeminjaman statusBaru,
  ) async {
    final Barang? barang = await hive.getBarangById(peminjaman.barangId);
    if (barang == null) {
      return;
    }
    if (statusBaru == StatusPeminjaman.dipinjam &&
        barang.status != StatusBarang.dipinjam) {
      await hive.simpanBarang(
        barang.copyWith(
          status: StatusBarang.dipinjam,
          updatedAt: DateTime.now(),
          isSynced: false,
        ),
      );
      return;
    }
    if (statusBaru == StatusPeminjaman.dikembalikan) {
      final List<Peminjaman> semua = await hive.getSemuaPeminjaman(
        termasukTerhapus: false,
      );
      final bool masihDipinjam = semua.any(
        (Peminjaman item) =>
            item.id != peminjaman.id &&
            item.barangId == peminjaman.barangId &&
            item.status == StatusPeminjaman.dipinjam,
      );
      if (!masihDipinjam && barang.status == StatusBarang.dipinjam) {
        await hive.simpanBarang(
          barang.copyWith(
            status: StatusBarang.tersedia,
            updatedAt: DateTime.now(),
            isSynced: false,
          ),
        );
      }
    }
  }

  static const Map<StatusPeminjaman, Set<StatusPeminjaman>> _transisiStatus =
      <StatusPeminjaman, Set<StatusPeminjaman>>{
        StatusPeminjaman.menunggu: <StatusPeminjaman>{
          StatusPeminjaman.disetujui,
          StatusPeminjaman.ditolak,
          StatusPeminjaman.dibatalkan,
        },
        StatusPeminjaman.disetujui: <StatusPeminjaman>{
          StatusPeminjaman.dipinjam,
          StatusPeminjaman.dibatalkan,
        },
        StatusPeminjaman.dipinjam: <StatusPeminjaman>{
          StatusPeminjaman.dikembalikan,
        },
        StatusPeminjaman.bentrok: <StatusPeminjaman>{
          StatusPeminjaman.menunggu,
          StatusPeminjaman.ditolak,
          StatusPeminjaman.dibatalkan,
        },
        StatusPeminjaman.dikembalikan: <StatusPeminjaman>{},
        StatusPeminjaman.ditolak: <StatusPeminjaman>{},
        StatusPeminjaman.dibatalkan: <StatusPeminjaman>{},
      };

  @override
  Future<void> ubahStatusPeminjaman({
    required String id,
    required StatusPeminjaman status,
    String? alasan,
    DateTime? tanggalPinjam,
    DateTime? tanggalKembali,
    String? keperluan,
    String? catatan,
  }) async {
    final Peminjaman? lama = await hive.getPeminjamanById(id);
    if (lama == null || lama.isDeleted) {
      throw const AppFailure('Peminjaman tidak ditemukan.');
    }

    final Set<StatusPeminjaman> diizinkan =
        _transisiStatus[lama.status] ?? const <StatusPeminjaman>{};
    if (!diizinkan.contains(status)) {
      throw AppFailure(
        'Status ${lama.status.label} tidak dapat diubah menjadi ${status.label}.',
      );
    }

    final String alasanBersih = (alasan ?? '').trim();
    if (status == StatusPeminjaman.ditolak && alasanBersih.isEmpty) {
      throw const AppFailure('Alasan penolakan wajib diisi.');
    }
    if (alasanBersih.length > 255) {
      throw const AppFailure('Alasan maksimal 255 karakter.');
    }

    final DateTime mulai = DateHelper.dateOnly(
      tanggalPinjam ?? lama.tanggalPinjam,
    );
    final DateTime selesai = DateHelper.dateOnly(
      tanggalKembali ?? lama.tanggalKembali,
    );
    if (selesai.isBefore(mulai)) {
      throw const AppFailure(
        'Tanggal kembali tidak boleh sebelum tanggal pinjam.',
      );
    }

    if (status == StatusPeminjaman.disetujui ||
        status == StatusPeminjaman.dipinjam) {
      final bool bentrok = await cekBentrok(
        barangId: lama.barangId,
        tanggalPinjam: mulai,
        tanggalKembali: selesai,
        kecualiId: lama.id,
      );
      if (bentrok) {
        throw const AppFailure(
          'Jadwal bentrok dengan peminjaman lain yang sudah disetujui.',
        );
      }
    }

    final Peminjaman baru = lama.copyWith(
      status: status,
      alasanPenolakan: alasanBersih.isEmpty ? null : alasanBersih,
      bersihkanAlasan:
          alasanBersih.isEmpty &&
          status != StatusPeminjaman.ditolak &&
          status != StatusPeminjaman.dibatalkan,
      tanggalPinjam: mulai,
      tanggalKembali: selesai,
      keperluan: keperluan?.trim(),
      catatan: catatan?.trim(),
      updatedAt: DateTime.now(),
      isSynced: false,
    );
    await hive.simpanPeminjaman(baru);
    await _sinkronkanStatusBarang(baru, status);
  }

  @override
  Future<void> batalkanPeminjaman(String id, {String? alasan}) {
    return ubahStatusPeminjaman(
      id: id,
      status: StatusPeminjaman.dibatalkan,
      alasan: alasan,
    );
  }

  @override
  Future<void> hapusPeminjaman(String id) async {
    final Peminjaman? peminjaman = await hive.getPeminjamanById(id);
    if (peminjaman == null) {
      throw const AppFailure('Peminjaman tidak ditemukan.');
    }
    if (peminjaman.status == StatusPeminjaman.dipinjam) {
      throw const AppFailure(
        'Peminjaman yang sedang berjalan belum dapat dihapus.',
      );
    }
    await hive.simpanPeminjaman(
      peminjaman.copyWith(
        isDeleted: true,
        isSynced: false,
        updatedAt: DateTime.now(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sinkronisasi
  // ---------------------------------------------------------------------------

  @override
  Future<DateTime?> ambilLastSync() async {
    final DateTime? barang = await hive.ambilLastSyncBarang();
    final DateTime? peminjaman = await hive.ambilLastSyncPeminjaman();
    if (barang == null) {
      return peminjaman;
    }
    if (peminjaman == null) {
      return barang;
    }
    return barang.isAfter(peminjaman) ? barang : peminjaman;
  }

  @override
  Future<int> jumlahBelumSinkron() => hive.jumlahBelumSinkron();

  Future<void> _gabungBarangDariServer(Barang server) async {
    final Barang? lokal = await hive.getBarangById(server.id);
    if (lokal != null && !lokal.isSynced) {
      // Perubahan lokal yang belum terkirim selalu menang.
      return;
    }
    await hive.simpanBarang(server.copyWith(isSynced: true));
  }

  Future<void> _gabungPeminjamanDariServer(Peminjaman server) async {
    final Peminjaman? lokal = await hive.getPeminjamanById(server.id);
    if (lokal != null && !lokal.isSynced) {
      return;
    }
    await hive.simpanPeminjaman(
      server.copyWith(isSynced: true, sudahDiServer: true),
    );
  }

  Future<void> _tandaiBentrok(Peminjaman peminjaman, ApiException error) async {
    await hive.simpanPeminjaman(
      peminjaman.copyWith(
        status: StatusPeminjaman.bentrok,
        alasanPenolakan: error.message,
        updatedAt: DateTime.now(),
        isSynced: false,
      ),
    );
  }

  @override
  Future<SyncOutcome> sinkronkan() async {
    final ApiService? api = this.api;
    if (api == null) {
      _modeLokal = true;
      return const SyncOutcome(
        offline: true,
        pesan: 'Client API belum dikonfigurasi. Data tetap tersimpan lokal.',
      );
    }

    int terkirimBarang = 0;
    int terkirimPeminjaman = 0;
    int ditarikBarang = 0;
    int ditarikPeminjaman = 0;
    final List<String> konflik = <String>[];
    final List<String> gagal = <String>[];
    ApiException? gangguanKoneksi;
    DateTime? waktuServer;

    // 1. Kirim barang lebih dulu: peminjaman memiliki foreign key ke barang.
    final List<Barang> pendingBarang = await hive.getBarangBelumSinkron();
    for (final Barang item in pendingBarang) {
      try {
        if (item.isDeleted) {
          try {
            await api.deleteBarang(item.id);
          } on ApiException catch (error) {
            if (error.statusCode != 404) {
              rethrow;
            }
          }
          await hive.hapusBarangLokal(item.id);
        } else {
          final Barang tersimpan = await api.postBarang(item);
          await hive.simpanBarang(tersimpan);
        }
        terkirimBarang++;
      } on ApiException catch (error) {
        if (error.jaringan) {
          gangguanKoneksi = error;
          break;
        }
        gagal.add('Barang "${item.nama}": ${error.message}');
      } catch (error) {
        gagal.add('Barang "${item.nama}": $error');
      }
    }

    // 2. Kirim peminjaman. POST untuk baris baru, PUT untuk perubahan.
    if (gangguanKoneksi == null) {
      final List<Peminjaman> pendingPeminjaman = await hive
          .getPeminjamanBelumSinkron();
      for (final Peminjaman item in pendingPeminjaman) {
        try {
          if (item.isDeleted) {
            try {
              await api.deletePeminjaman(item.id);
            } on ApiException catch (error) {
              if (error.statusCode != 404) {
                rethrow;
              }
            }
            await hive.hapusPeminjamanLokal(item.id);
          } else {
            final Peminjaman tersimpan = item.sudahDiServer
                ? await api.putPeminjaman(item)
                : await api.postPeminjaman(item);
            await hive.simpanPeminjaman(tersimpan);
          }
          terkirimPeminjaman++;
        } on ApiException catch (error) {
          if (error.jaringan) {
            gangguanKoneksi = error;
            break;
          }
          if (error.bentrok) {
            await _tandaiBentrok(item, error);
            konflik.add(item.id);
          } else {
            gagal.add('Peminjaman ${item.barangNama}: ${error.message}');
          }
        } catch (error) {
          gagal.add('Peminjaman ${item.barangNama}: $error');
        }
      }
    }

    // 3. Tarik perubahan server; lewati baris lokal yang masih pending.
    if (gangguanKoneksi == null) {
      try {
        final ApiPull<Barang> tarikBarang = await api.getBarang(
          since: await hive.ambilLastSyncBarang(),
        );
        for (final Barang item in tarikBarang.data) {
          await _gabungBarangDariServer(item);
        }
        await hive.simpanLastSyncBarang(tarikBarang.waktuServer);
        ditarikBarang = tarikBarang.data.length;
        waktuServer = tarikBarang.waktuServer;

        final ApiPull<Peminjaman> tarikPeminjaman = await api.getPeminjaman(
          since: await hive.ambilLastSyncPeminjaman(),
        );
        for (final Peminjaman item in tarikPeminjaman.data) {
          await _gabungPeminjamanDariServer(item);
        }
        await hive.simpanLastSyncPeminjaman(tarikPeminjaman.waktuServer);
        ditarikPeminjaman = tarikPeminjaman.data.length;
        waktuServer = tarikPeminjaman.waktuServer;
      } on ApiException catch (error) {
        if (error.jaringan) {
          gangguanKoneksi = error;
        } else {
          gagal.add('Gagal menarik data server: ${error.message}');
        }
      } catch (error) {
        gagal.add('Gagal menarik data server: $error');
      }
    }

    if (gangguanKoneksi != null) {
      _modeLokal = true;
      return SyncOutcome(
        offline: true,
        terkirimBarang: terkirimBarang,
        terkirimPeminjaman: terkirimPeminjaman,
        ditarikBarang: ditarikBarang,
        ditarikPeminjaman: ditarikPeminjaman,
        konflik: konflik,
        gagal: gagal,
        waktuServer: waktuServer,
        pesan: gangguanKoneksi.message,
      );
    }

    _modeLokal = false;
    return SyncOutcome(
      offline: false,
      terkirimBarang: terkirimBarang,
      terkirimPeminjaman: terkirimPeminjaman,
      ditarikBarang: ditarikBarang,
      ditarikPeminjaman: ditarikPeminjaman,
      konflik: konflik,
      gagal: gagal,
      waktuServer: waktuServer,
    );
  }

  // ---------------------------------------------------------------------------
  // Akun & sesi
  // ---------------------------------------------------------------------------

  @override
  Future<Session> login({
    required String identifier,
    required String password,
  }) {
    return hive.loginLokal(identifier: identifier, password: password);
  }

  @override
  Future<Session?> ambilSesi() => hive.ambilSesi();

  @override
  Future<void> logout() => hive.hapusSesi();
}
