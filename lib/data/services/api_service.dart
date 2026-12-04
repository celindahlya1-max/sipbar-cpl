import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config.dart';
import '../../core/utils/app_failure.dart';
import '../../domain/models/barang.dart';
import '../../domain/models/peminjaman.dart';

/// Kegagalan komunikasi dengan REST API.
///
/// Mewarisi [AppFailure] agar lapisan UI dapat menampilkan pesan yang sama
/// tanpa perlu mengetahui detail HTTP.
class ApiException extends AppFailure {
  const ApiException(
    super.message, {
    this.statusCode,
    this.code,
    this.jaringan = false,
  });

  final int? statusCode;
  final String? code;
  final bool jaringan;

  /// true bila server menolak karena jadwal peminjaman bentrok (HTTP 409).
  bool get bentrok => statusCode == 409 || code == 'bentrok';
}

/// Ringkasan respons `GET /health`.
class HealthStatus {
  const HealthStatus({
    required this.database,
    required this.waktuServer,
    required this.zonaWaktu,
  });

  final String database;
  final DateTime waktuServer;
  final String zonaWaktu;

  factory HealthStatus.fromJson(Map<String, Object?> json) {
    return HealthStatus(
      database: (json['database'] as String?) ?? '',
      waktuServer:
          DateTime.tryParse((json['waktuServer'] as String?) ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      zonaWaktu: (json['zonaWaktu'] as String?) ?? '',
    );
  }
}

/// Hasil tarikan data beserta waktu server untuk metadata `lastSync`.
class ApiPull<T> {
  const ApiPull({required this.data, required this.waktuServer});

  final List<T> data;
  final DateTime waktuServer;
}

/// Client REST SIPBAR CPL.
///
/// Semua request memakai batas waktu [AppConfig.batasWaktuRequest]. Client
/// menerima [http.Client] dari luar supaya dapat diuji dengan `MockClient`.
class ApiService {
  ApiService({http.Client? client, String? baseUrl, Duration? batasWaktu})
    : _client = client ?? http.Client(),
      _baseUrl = (baseUrl ?? AppConfig.baseUrl).replaceAll(RegExp(r'/+$'), ''),
      _batasWaktu = batasWaktu ?? AppConfig.batasWaktuRequest;

  final http.Client _client;
  final String _baseUrl;
  final Duration _batasWaktu;

  static const Map<String, String> _headerJson = <String, String>{
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=utf-8',
  };

  static const Map<String, String> _headerTerima = <String, String>{
    'Accept': 'application/json',
  };

  Uri _uri(String path, {Map<String, String>? query}) {
    final Uri dasar = Uri.parse('$_baseUrl$path');
    return query == null ? dasar : dasar.replace(queryParameters: query);
  }

  Future<http.Response> _kirim(Future<http.Response> Function() aksi) async {
    try {
      return await aksi().timeout(_batasWaktu);
    } on TimeoutException {
      throw ApiException(
        'Server tidak merespons dalam ${_batasWaktu.inSeconds} detik. '
        'Periksa koneksi lalu coba lagi.',
        jaringan: true,
      );
    } on SocketException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa jaringan atau alamat API.',
        jaringan: true,
      );
    } on http.ClientException {
      throw const ApiException(
        'Koneksi ke server terputus. Silakan coba lagi.',
        jaringan: true,
      );
    }
  }

  /// Memanggil `GET /health` untuk memastikan server dan MySQL siap.
  Future<HealthStatus> health() async {
    final http.Response respons = await _kirim(
      () => _client.get(_uri('/health'), headers: _headerTerima),
    );
    _pastikanSukses(respons);
    final Map<String, Object?> data = _bacaMap(respons);
    return HealthStatus.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Barang
  // -------------------------------------------------------------------------

  /// Mengambil barang yang berubah setelah [since].
  ///
  /// Tanpa [since], seluruh barang (termasuk yang soft-delete) diambil agar
  /// cache lokal dapat diselaraskan saat sinkronisasi penuh.
  Future<ApiPull<Barang>> getBarang({DateTime? since}) async {
    final http.Response respons = await _kirim(
      () => _client.get(
        _uri(
          '/barang',
          query: since == null
              ? null
              : <String, String>{'since': since.toUtc().toIso8601String()},
        ),
        headers: _headerTerima,
      ),
    );
    _pastikanSukses(respons);
    final List<dynamic> data = _bacaList(respons);
    final List<Barang> hasil = <Barang>[
      for (final dynamic baris in data)
        Barang.fromApiJson(Map<String, Object?>.from(baris as Map)),
    ];
    return ApiPull<Barang>(data: hasil, waktuServer: _waktuServer(respons));
  }

  /// Membuat barang baru (atau upsert berdasarkan id di server).
  Future<Barang> postBarang(Barang barang) async {
    final http.Response respons = await _kirim(
      () => _client.post(
        _uri('/barang'),
        headers: _headerJson,
        body: jsonEncode(barang.toApiJson()),
      ),
    );
    _pastikanSukses(respons);
    return Barang.fromApiJson(_bacaMap(respons));
  }

  /// Memperbarui barang berdasarkan id.
  Future<Barang> putBarang(Barang barang) async {
    final http.Response respons = await _kirim(
      () => _client.put(
        _uri('/barang/${barang.id}'),
        headers: _headerJson,
        body: jsonEncode(barang.toApiJson()),
      ),
    );
    _pastikanSukses(respons);
    return Barang.fromApiJson(_bacaMap(respons));
  }

  /// Menghapus barang (soft delete di server).
  Future<void> deleteBarang(String id) async {
    final http.Response respons = await _kirim(
      () => _client.delete(_uri('/barang/$id'), headers: _headerJson),
    );
    _pastikanSukses(respons);
  }

  // -------------------------------------------------------------------------
  // Peminjaman
  // -------------------------------------------------------------------------

  Future<ApiPull<Peminjaman>> getPeminjaman({DateTime? since}) async {
    final http.Response respons = await _kirim(
      () => _client.get(
        _uri(
          '/peminjaman',
          query: since == null
              ? null
              : <String, String>{'since': since.toUtc().toIso8601String()},
        ),
        headers: _headerTerima,
      ),
    );
    _pastikanSukses(respons);
    final List<dynamic> data = _bacaList(respons);
    final List<Peminjaman> hasil = <Peminjaman>[
      for (final dynamic baris in data)
        Peminjaman.fromApiJson(Map<String, Object?>.from(baris as Map)),
    ];
    return ApiPull<Peminjaman>(data: hasil, waktuServer: _waktuServer(respons));
  }

  Future<Peminjaman> postPeminjaman(Peminjaman peminjaman) async {
    final http.Response respons = await _kirim(
      () => _client.post(
        _uri('/peminjaman'),
        headers: _headerJson,
        body: jsonEncode(peminjaman.toApiJson()),
      ),
    );
    _pastikanSukses(respons);
    return Peminjaman.fromApiJson(_bacaMap(respons));
  }

  Future<Peminjaman> putPeminjaman(Peminjaman peminjaman) async {
    final http.Response respons = await _kirim(
      () => _client.put(
        _uri('/peminjaman/${peminjaman.id}'),
        headers: _headerJson,
        body: jsonEncode(peminjaman.toApiJson()),
      ),
    );
    _pastikanSukses(respons);
    return Peminjaman.fromApiJson(_bacaMap(respons));
  }

  Future<void> deletePeminjaman(String id) async {
    final http.Response respons = await _kirim(
      () => _client.delete(_uri('/peminjaman/$id'), headers: _headerJson),
    );
    _pastikanSukses(respons);
  }

  void _pastikanSukses(http.Response respons) {
    if (respons.statusCode >= 200 && respons.statusCode < 300) {
      return;
    }

    String? kode;
    String? pesan;
    try {
      final Object? data = jsonDecode(respons.body);
      if (data is Map) {
        kode = data['error'] as String?;
        pesan = data['message'] as String?;
      }
    } catch (_) {
      // Body error tidak selalu JSON; pesan fallback di bawah tetap aman.
    }

    final bool bentrok = respons.statusCode == 409;
    final String pesanAkhir = (pesan != null && pesan.trim().isNotEmpty)
        ? pesan.trim()
        : bentrok
        ? 'Jadwal bentrok dengan peminjaman lain.'
        : _pesanStatus(respons.statusCode);
    throw ApiException(
      pesanAkhir,
      statusCode: respons.statusCode,
      code: kode ?? (bentrok ? 'bentrok' : null),
    );
  }

  Map<String, Object?> _bacaMap(http.Response respons) {
    final Object? data = _bacaJson(respons);
    if (data is! Map) {
      throw const ApiException('Respons server bukan objek JSON yang valid.');
    }
    return Map<String, Object?>.from(data);
  }

  List<dynamic> _bacaList(http.Response respons) {
    final Object? data = _bacaJson(respons);
    if (data is! List) {
      throw const ApiException('Respons server bukan daftar JSON yang valid.');
    }
    return data;
  }

  Object? _bacaJson(http.Response respons) {
    if (respons.body.trim().isEmpty) {
      throw const ApiException('Server mengirim respons kosong.');
    }
    try {
      return jsonDecode(respons.body);
    } on FormatException {
      throw const ApiException('Respons server tidak dapat dibaca.');
    }
  }

  DateTime _waktuServer(http.Response respons) {
    // Nama header HTTP tidak peka huruf besar/kecil, tetapi Map di Dart peka.
    String? teks;
    for (final MapEntry<String, String> header in respons.headers.entries) {
      if (header.key.toLowerCase() == 'x-server-time') {
        teks = header.value;
        break;
      }
    }
    return DateTime.tryParse(teks ?? '')?.toUtc() ?? DateTime.now().toUtc();
  }

  String _pesanStatus(int status) {
    return switch (status) {
      400 => 'Data yang dikirim tidak valid.',
      404 => 'Data tidak ditemukan di server.',
      409 => 'Jadwal bentrok dengan peminjaman lain.',
      >= 500 => 'Terjadi kesalahan di server. Silakan coba lagi.',
      _ => 'Server mengembalikan status $status.',
    };
  }

  /// Menutup koneksi HTTP yang dipegang client.
  void close() => _client.close();
}
