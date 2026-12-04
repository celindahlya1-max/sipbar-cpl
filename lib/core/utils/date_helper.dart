import 'package:intl/intl.dart';

/// Utilitas tanggal SIPBAR CPL.
///
/// Tanggal disimpan sebagai teks `yyyy-MM-dd` di Hive, MySQL, maupun JSON API.
/// Dengan format itu, perbandingan jadwal bisa memakai urutan leksikografis,
/// contoh: '2026-10-05' < '2026-10-12'.
class DateHelper {
  const DateHelper._();

  /// Hanya menerima format penyimpanan resmi `yyyy-MM-dd`.
  static final RegExp _polaIsoDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Membuang bagian jam agar perbandingan tanggal tidak terpengaruh waktu.
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Format penyimpanan database: 2026-10-05.
  static String toIsoDate(DateTime value) {
    final DateTime tanggal = dateOnly(value);
    final String bulan = tanggal.month.toString().padLeft(2, '0');
    final String hari = tanggal.day.toString().padLeft(2, '0');
    return '${tanggal.year}-$bulan-$hari';
  }

  /// Membaca kembali teks `yyyy-MM-dd` menjadi [DateTime].
  ///
  /// Melempar [FormatException] bila format atau nilainya tidak valid, sehingga
  /// tanggal salah (misal `31-12-2026`) tidak diam-diam dinormalkan Dart.
  static DateTime parseIsoDate(String value) {
    final RegExpMatch? cocok = _polaIsoDate.firstMatch(value);
    if (cocok == null) {
      throw FormatException('Format tanggal harus yyyy-MM-dd', value);
    }
    final int tahun = int.parse(cocok.group(1)!);
    final int bulan = int.parse(cocok.group(2)!);
    final int hari = int.parse(cocok.group(3)!);
    final DateTime hasil = DateTime(tahun, bulan, hari);
    if (hasil.year != tahun || hasil.month != bulan || hasil.day != hari) {
      throw FormatException('Tanggal tidak valid', value);
    }
    return hasil;
  }

  /// Versi aman untuk data lama atau kolom kosong.
  static DateTime? tryParseIsoDate(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }
    try {
      return parseIsoDate(value);
    } on FormatException {
      return null;
    }
  }

  /// Tanggal hari ini tanpa jam (untuk validasi & menandai keterlambatan).
  static DateTime today() => dateOnly(DateTime.now());

  /// Label tampilan Bahasa Indonesia, contoh: 05 Okt 2026.
  static String formatTanggal(DateTime value) =>
      DateFormat('dd MMM yyyy', 'id_ID').format(value);

  /// Label untuk metadata "Terakhir diperbarui".
  static String formatWaktu(DateTime value) =>
      DateFormat('dd MMM yyyy HH:mm', 'id_ID').format(value);
}
