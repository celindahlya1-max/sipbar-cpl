import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sipbar_cpl/core/utils/app_failure.dart';
import 'package:sipbar_cpl/data/repositories/sipbar_repository_hybrid_impl.dart';
import 'package:sipbar_cpl/data/services/api_service.dart';
import 'package:sipbar_cpl/data/services/hive_service.dart';
import 'package:sipbar_cpl/domain/models/barang.dart';
import 'package:sipbar_cpl/domain/models/peminjaman.dart';
import 'package:sipbar_cpl/domain/models/sync_outcome.dart';
import 'package:sipbar_cpl/core/utils/date_helper.dart';

Barang _barang({
  String id = '11111111-1111-4111-8111-111111111111',
  bool isSynced = false,
}) {
  return Barang(
    id: id,
    nama: 'Proyektor Epson',
    kategori: KategoriBarang.elektronik,
    organisasi: 'HIMA Teknologi Informasi',
    kondisi: KondisiBarang.baik,
    deskripsi: 'Proyektor 3000 lumen',
    status: StatusBarang.tersedia,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
    isSynced: isSynced,
  );
}

Peminjaman _peminjaman({
  String id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  String barangId = '11111111-1111-4111-8111-111111111111',
  String nim = '23100001',
  String keperluan = 'Rapat organisasi',
  StatusPeminjaman status = StatusPeminjaman.menunggu,
  DateTime? mulai,
  DateTime? selesai,
  bool isSynced = false,
  bool sudahDiServer = false,
}) {
  final DateTime awal =
      mulai ?? DateHelper.today().add(const Duration(days: 1));
  final DateTime akhir = selesai ?? awal.add(const Duration(days: 2));
  return Peminjaman(
    id: id,
    barangId: barangId,
    barangNama: 'Proyektor Epson',
    peminjamNama: 'Rina Peminjam',
    peminjamNim: nim,
    organisasi: 'HIMA Teknologi Informasi',
    keperluan: keperluan,
    tanggalPinjam: awal,
    tanggalKembali: akhir,
    status: status,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
    isSynced: isSynced,
    sudahDiServer: sudahDiServer,
  );
}

/// Server REST tiruan yang menyimpan data di memori.
class _Server {
  _Server({this.tolakPeminjaman = false});

  final bool tolakPeminjaman;
  final Map<String, Map<String, Object?>> barang =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> peminjaman =
      <String, Map<String, Object?>>{};

  late final ApiService api = ApiService(
    baseUrl: 'http://localhost:3000',
    client: MockClient(_tangani),
  );

  Map<String, String> _header() {
    return <String, String>{
      'content-type': 'application/json',
      'X-Server-Time': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, Object?> _baca(http.Request request) {
    return Map<String, Object?>.from(
      jsonDecode(request.body) as Map<dynamic, dynamic>,
    );
  }

  Future<http.Response> _tangani(http.Request request) async {
    final String jalur = request.url.path;

    if (request.method == 'GET' && jalur == '/barang') {
      return http.Response(
        jsonEncode(barang.values.toList()),
        200,
        headers: _header(),
      );
    }
    if (request.method == 'GET' && jalur == '/peminjaman') {
      return http.Response(
        jsonEncode(peminjaman.values.toList()),
        200,
        headers: _header(),
      );
    }
    if (request.method == 'POST' && jalur == '/barang') {
      final Map<String, Object?> data = _baca(request);
      final String id = data['id'] as String;
      final Map<String, Object?> tersimpan = <String, Object?>{
        ...data,
        'isDeleted': false,
      };
      barang[id] = tersimpan;
      return http.Response(jsonEncode(tersimpan), 201, headers: _header());
    }
    if (request.method == 'POST' && jalur == '/peminjaman') {
      if (tolakPeminjaman) {
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': 'bentrok',
            'message': 'Jadwal bentrok dengan peminjaman lain',
          }),
          409,
          headers: _header(),
        );
      }
      final Map<String, Object?> data = _baca(request);
      final String id = data['id'] as String;
      final Map<String, Object?> tersimpan = <String, Object?>{
        ...data,
        'isDeleted': false,
      };
      peminjaman[id] = tersimpan;
      return http.Response(jsonEncode(tersimpan), 201, headers: _header());
    }
    if (request.method == 'PUT' && jalur.startsWith('/peminjaman/')) {
      final String id = jalur.split('/').last;
      final Map<String, Object?> data = _baca(request);
      final Map<String, Object?> tersimpan = <String, Object?>{
        ...data,
        'isDeleted': false,
      };
      peminjaman[id] = tersimpan;
      return http.Response(jsonEncode(tersimpan), 200, headers: _header());
    }

    return http.Response(
      jsonEncode(<String, Object?>{
        'error': 'tidak_ditemukan',
        'message': 'Endpoint belum disiapkan pada test.',
      }),
      404,
      headers: _header(),
    );
  }
}

void main() {
  late Directory folder;
  late HiveService hive;

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('sipbar_repo_test_');
    Hive.init(folder.path);
    hive = HiveService();
    await hive.init();
  });

  setUp(() async {
    for (final String nama in <String>[
      HiveService.boxBarang,
      HiveService.boxPeminjaman,
      HiveService.boxMeta,
    ]) {
      await Hive.box<dynamic>(nama).clear();
    }
  });

  tearDownAll(() async {
    await hive.close();
    await folder.delete(recursive: true);
  });

  test('sinkron mengirim barang lalu peminjaman dan menarik balik', () async {
    final _Server server = _Server();
    addTearDown(server.api.close);
    final SipbarRepositoryHybridImpl repo = SipbarRepositoryHybridImpl(
      hive: hive,
      api: server.api,
    );

    final Barang barang = _barang();
    final Peminjaman peminjaman = _peminjaman();
    await repo.simpanBarang(barang);
    await repo.simpanPeminjaman(peminjaman);
    expect(await repo.jumlahBelumSinkron(), 2);

    final SyncOutcome hasil = await repo.sinkronkan();

    expect(hasil.offline, isFalse);
    expect(hasil.terkirimBarang, 1);
    expect(hasil.terkirimPeminjaman, 1);
    expect(hasil.ditarikBarang, 1);
    expect(hasil.ditarikPeminjaman, 1);
    expect(hasil.adaKonflik, isFalse);
    expect(server.barang.containsKey(barang.id), isTrue);
    expect(server.peminjaman.containsKey(peminjaman.id), isTrue);
    expect(await repo.jumlahBelumSinkron(), 0);
    expect((await repo.getBarangById(barang.id))!.isSynced, isTrue);
    expect((await repo.getPeminjamanById(peminjaman.id))!.isSynced, isTrue);
  });

  test('HTTP 409 menandai bentrok tanpa membuang pengajuan lokal', () async {
    final _Server server = _Server(tolakPeminjaman: true);
    addTearDown(server.api.close);
    final SipbarRepositoryHybridImpl repo = SipbarRepositoryHybridImpl(
      hive: hive,
      api: server.api,
    );

    final Barang barang = _barang(isSynced: true);
    final Peminjaman peminjaman = _peminjaman();
    await hive.simpanBarang(barang);
    await hive.simpanPeminjaman(peminjaman);

    final SyncOutcome hasil = await repo.sinkronkan();

    expect(hasil.offline, isFalse);
    expect(hasil.adaKonflik, isTrue);
    expect(hasil.konflik, <String>[peminjaman.id]);
    final Peminjaman lokal = (await repo.getPeminjamanById(peminjaman.id))!;
    expect(lokal.status, StatusPeminjaman.bentrok);
    expect(lokal.isDeleted, isFalse);
    expect(lokal.isSynced, isFalse);
    expect(lokal.alasanPenolakan, isNotNull);
    expect(server.peminjaman, isEmpty);
    expect(await repo.jumlahBelumSinkron(), 1);
  });
  test(
    'transisi status menyesuaikan status barang dan menolak lompatan',
    () async {
      final SipbarRepositoryHybridImpl repo = SipbarRepositoryHybridImpl(
        hive: hive,
      );
      final Barang barang = _barang();
      final Peminjaman peminjaman = _peminjaman();
      await repo.simpanBarang(barang);
      await repo.simpanPeminjaman(peminjaman);

      await repo.ubahStatusPeminjaman(
        id: peminjaman.id,
        status: StatusPeminjaman.disetujui,
      );
      expect(
        (await repo.getPeminjamanById(peminjaman.id))!.status,
        StatusPeminjaman.disetujui,
      );
      expect(
        (await repo.getBarangById(barang.id))!.status,
        StatusBarang.tersedia,
      );

      await repo.ubahStatusPeminjaman(
        id: peminjaman.id,
        status: StatusPeminjaman.dipinjam,
      );
      expect(
        (await repo.getBarangById(barang.id))!.status,
        StatusBarang.dipinjam,
      );

      await repo.ubahStatusPeminjaman(
        id: peminjaman.id,
        status: StatusPeminjaman.dikembalikan,
      );
      expect(
        (await repo.getBarangById(barang.id))!.status,
        StatusBarang.tersedia,
      );

      await expectLater(
        repo.ubahStatusPeminjaman(
          id: peminjaman.id,
          status: StatusPeminjaman.disetujui,
        ),
        throwsA(isA<AppFailure>()),
      );
      expect(
        (await repo.getPeminjamanById(peminjaman.id))!.status,
        StatusPeminjaman.dikembalikan,
      );
    },
  );

  test('persetujuan kedua pada jadwal yang sama ditolak', () async {
    final SipbarRepositoryHybridImpl repo = SipbarRepositoryHybridImpl(
      hive: hive,
    );
    final Barang barang = _barang();
    await repo.simpanBarang(barang);
    final DateTime mulai = DateHelper.today().add(const Duration(days: 2));
    final DateTime selesai = mulai.add(const Duration(days: 2));
    final Peminjaman pertama = _peminjaman(
      id: 'pmj-1',
      mulai: mulai,
      selesai: selesai,
    );
    final Peminjaman kedua = _peminjaman(
      id: 'pmj-2',
      nim: '23100002',
      mulai: mulai,
      selesai: selesai,
    );
    await repo.simpanPeminjaman(pertama);
    await repo.simpanPeminjaman(kedua);

    await repo.ubahStatusPeminjaman(
      id: pertama.id,
      status: StatusPeminjaman.disetujui,
    );
    await expectLater(
      repo.ubahStatusPeminjaman(
        id: kedua.id,
        status: StatusPeminjaman.disetujui,
      ),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure error) => error.message,
          'pesan',
          contains('bentrok'),
        ),
      ),
    );
    expect(
      (await repo.getPeminjamanById(kedua.id))!.status,
      StatusPeminjaman.menunggu,
    );
  });
  test(
    'validasi nama, keperluan, tanggal lalu, dan alasan penolakan',
    () async {
      final SipbarRepositoryHybridImpl repo = SipbarRepositoryHybridImpl(
        hive: hive,
      );
      await expectLater(
        repo.simpanBarang(_barang().copyWith(nama: 'ab')),
        throwsA(isA<AppFailure>()),
      );

      final Barang barang = _barang();
      await repo.simpanBarang(barang);
      await expectLater(
        repo.simpanPeminjaman(_peminjaman(keperluan: 'abc')),
        throwsA(isA<AppFailure>()),
      );
      final DateTime kemarin = DateHelper.today().subtract(
        const Duration(days: 2),
      );
      await expectLater(
        repo.simpanPeminjaman(_peminjaman(mulai: kemarin, selesai: kemarin)),
        throwsA(isA<AppFailure>()),
      );

      final Peminjaman pengajuan = _peminjaman();
      await repo.simpanPeminjaman(pengajuan);
      await expectLater(
        repo.ubahStatusPeminjaman(
          id: pengajuan.id,
          status: StatusPeminjaman.ditolak,
        ),
        throwsA(isA<AppFailure>()),
      );
      await repo.ubahStatusPeminjaman(
        id: pengajuan.id,
        status: StatusPeminjaman.ditolak,
        alasan: 'Dokumen peminjaman belum lengkap.',
      );
      expect(
        (await repo.getPeminjamanById(pengajuan.id))!.alasanPenolakan,
        'Dokumen peminjaman belum lengkap.',
      );
    },
  );

  test('kegagalan jaringan mempertahankan pending lokal', () async {
    final ApiService api = ApiService(
      baseUrl: 'http://localhost:3000',
      client: MockClient((http.Request request) async {
        throw const SocketException('server tidak terjangkau');
      }),
    );
    addTearDown(api.close);
    final SipbarRepositoryHybridImpl repo = SipbarRepositoryHybridImpl(
      hive: hive,
      api: api,
    );
    await repo.simpanBarang(_barang());

    final SyncOutcome hasil = await repo.sinkronkan();

    expect(hasil.offline, isTrue);
    expect(hasil.totalTerkirim, 0);
    expect(await repo.jumlahBelumSinkron(), 1);
    final Barang? lokal = await repo.getBarangById(
      '11111111-1111-4111-8111-111111111111',
    );
    expect(lokal, isNotNull);
    expect(lokal!.isSynced, isFalse);
  });
}
