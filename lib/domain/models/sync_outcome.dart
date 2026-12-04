/// Hasil satu putaran sinkronisasi antara cache Hive dan REST API.
///
/// Objek ini sengaja tidak menyimpan detail HTTP. Lapisan UI hanya perlu tahu
/// apakah perangkat sedang offline, berapa baris yang berhasil dikirim/ditarik,
/// dan pengajuan mana yang ditolak server karena jadwal bentrok.
class SyncOutcome {
  const SyncOutcome({
    required this.offline,
    this.terkirimBarang = 0,
    this.terkirimPeminjaman = 0,
    this.ditarikBarang = 0,
    this.ditarikPeminjaman = 0,
    this.konflik = const <String>[],
    this.gagal = const <String>[],
    this.waktuServer,
    this.pesan,
  });

  /// true bila server tidak dapat dihubungi; data tetap aman di Hive.
  final bool offline;

  final int terkirimBarang;
  final int terkirimPeminjaman;
  final int ditarikBarang;
  final int ditarikPeminjaman;

  /// Id peminjaman yang ditolak server dengan HTTP 409.
  final List<String> konflik;

  /// Pesan kegagalan per baris yang tidak menghentikan seluruh sinkronisasi.
  final List<String> gagal;

  final DateTime? waktuServer;
  final String? pesan;

  int get totalTerkirim => terkirimBarang + terkirimPeminjaman;
  int get totalDitarik => ditarikBarang + ditarikPeminjaman;
  bool get adaKonflik => konflik.isNotEmpty;
  bool get adaKegagalan => gagal.isNotEmpty;

  /// Ringkasan singkat untuk SnackBar / kartu status.
  String get ringkasan {
    if (offline) {
      return pesan == null || pesan!.isEmpty
          ? 'Offline. Perubahan disimpan di perangkat.'
          : 'Offline: $pesan';
    }
    if (adaKonflik) {
      return '${konflik.length} pengajuan bentrok dan perlu diubah jadwalnya.';
    }
    if (totalTerkirim == 0 && totalDitarik == 0) {
      return 'Data sudah sinkron.';
    }
    return 'Sinkron selesai: $totalTerkirim dikirim, $totalDitarik ditarik.';
  }
}
