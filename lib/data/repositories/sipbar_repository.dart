import '../../domain/models/barang.dart';
import '../../domain/models/peminjaman.dart';
import '../../domain/models/session.dart';
import '../../domain/models/statistik_inventaris.dart';
import '../../domain/models/sync_outcome.dart';

/// Kontrak akses data SIPBAR CPL.
///
/// ViewModel hanya berbicara dengan antarmuka ini sehingga tidak perlu tahu
/// apakah data dilayani cache Hive atau REST API. Semua pembacaan tetap dari
/// cache; sinkronisasi dijalankan eksplisit lewat [sinkronkan].
abstract class SipbarRepository {
  /// true = sinkronisasi terakhir gagal karena jaringan / API belum tersedia.
  bool get modeLokal;

  // ---------------------------------------------------------------------------
  // Sinkronisasi
  // ---------------------------------------------------------------------------

  /// Mengirim perubahan lokal lalu menarik perubahan server.
  ///
  /// Tidak pernah membuang data lokal saat offline. Hasilnya dipakai UI untuk
  /// menampilkan status, jumlah pending, dan konflik jadwal.
  Future<SyncOutcome> sinkronkan();

  Future<DateTime?> ambilLastSync();

  Future<int> jumlahBelumSinkron();

  // ---------------------------------------------------------------------------
  // Barang
  // ---------------------------------------------------------------------------

  Future<List<Barang>> getDaftarBarang({
    String keyword = '',
    KategoriBarang? kategori,
  });

  Future<Barang?> getBarangById(String id);

  Future<int> hitungBarang();

  Future<StatistikInventaris> statistikInventaris();

  /// Simpan barang baru/perubahan ke cache lokal sebagai pending sync.
  Future<void> simpanBarang(Barang barang);

  /// Soft delete lokal; penghapusan di server dilakukan saat sinkronisasi.
  Future<void> hapusBarang(String id);

  // ---------------------------------------------------------------------------
  // Peminjaman
  // ---------------------------------------------------------------------------

  Future<List<Peminjaman>> getDaftarPeminjaman({
    String? peminjamNim,
    String? barangId,
  });

  Future<Peminjaman?> getPeminjamanById(String id);

  /// Menyimpan pengajuan baru atau perubahan jadwal ke cache lokal.
  Future<void> simpanPeminjaman(Peminjaman peminjaman);

  /// Mengubah status dengan validasi transisi dan pengecekan bentrok lokal.
  Future<void> ubahStatusPeminjaman({
    required String id,
    required StatusPeminjaman status,
    String? alasan,
    DateTime? tanggalPinjam,
    DateTime? tanggalKembali,
    String? keperluan,
    String? catatan,
  });

  Future<void> batalkanPeminjaman(String id, {String? alasan});

  /// Soft delete pengajuan (dipakai pengelola untuk membersihkan riwayat).
  Future<void> hapusPeminjaman(String id);

  /// Cek bentrok lokal terhadap pengajuan berstatus disetujui/dipinjam.
  Future<bool> cekBentrok({
    required String barangId,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    String? kecualiId,
  });

  // ---------------------------------------------------------------------------
  // Akun & sesi lokal
  // ---------------------------------------------------------------------------

  Future<Session> login({required String identifier, required String password});

  Future<Session?> ambilSesi();

  Future<void> logout();
}
