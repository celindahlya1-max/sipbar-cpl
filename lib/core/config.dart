/// Konfigurasi global aplikasi SIPBAR CPL.
///
/// `baseUrl` dapat dioverride saat menjalankan aplikasi, misalnya untuk
/// perangkat fisik yang berada di jaringan Wi-Fi yang sama dengan server:
///
/// flutter run --dart-define=SIPBAR_API_BASE_URL=http://192.168.1.10:3000
class AppConfig {
  const AppConfig._();

  /// Default Android emulator: 10.0.2.2 adalah loopback komputer host.
  static const String _baseUrlBawaan = 'http://10.0.2.2:3000';
  static const String _baseUrlOverride = String.fromEnvironment(
    'SIPBAR_API_BASE_URL',
  );

  static String get baseUrl {
    final String url = _baseUrlOverride.isEmpty
        ? _baseUrlBawaan
        : _baseUrlOverride;
    // Buang garis miring di akhir agar penggabungan path tidak dobel.
    return url.replaceAll(RegExp(r'/+$'), '');
  }

  /// Batas waktu setiap request API (spesifikasi: 10 detik).
  static const Duration batasWaktuRequest = Duration(seconds: 10);
}
