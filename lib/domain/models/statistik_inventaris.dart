/// Ringkasan angka untuk dashboard pengelola.
class StatistikInventaris {
  const StatistikInventaris({
    required this.totalBarang,
    required this.tersedia,
    required this.dipinjam,
    required this.menunggu,
    required this.disetujui,
    required this.sedangDipinjam,
    required this.terlambat,
    required this.belumSinkron,
  });

  final int totalBarang;
  final int tersedia;
  final int dipinjam;
  final int menunggu;
  final int disetujui;
  final int sedangDipinjam;
  final int terlambat;
  final int belumSinkron;

  static const StatistikInventaris kosong = StatistikInventaris(
    totalBarang: 0,
    tersedia: 0,
    dipinjam: 0,
    menunggu: 0,
    disetujui: 0,
    sedangDipinjam: 0,
    terlambat: 0,
    belumSinkron: 0,
  );
}
