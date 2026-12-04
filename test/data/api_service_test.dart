import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sipbar_cpl/data/services/api_service.dart';
import 'package:sipbar_cpl/domain/models/barang.dart';
import 'package:sipbar_cpl/domain/models/peminjaman.dart';

const String _baseUrl = 'http://localhost:3000';

Map<String, Object?> _jsonBarang({bool isDeleted = false}) {
  return <String, Object?>{
    'id': '11111111-1111-4111-8111-111111111111',
    'nama': 'Proyektor Epson',
    'kategori': 'Elektronik',
    'organisasi': 'HIMA Teknologi Informasi',
    'kondisi': 'Baik',
    'deskripsi': 'Proyektor 3000 lumen',
    'status': 'Tersedia',
    'createdAt': '2026-10-01T08:30:00.000Z',
    'updatedAt': '2026-10-02T09:15:00.000Z',
    'isDeleted': isDeleted,
  };
}

Map<String, Object?> _jsonPeminjaman() {
  return <String, Object?>{
    'id': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    'barangId': '11111111-1111-4111-8111-111111111111',
    'barangNama': 'Proyektor Epson',
    'peminjamNama': 'Rina Peminjam',
    'peminjamNim': '23100001',
    'organisasi': 'HIMA Teknologi Informasi',
    'keperluan': 'Rapat organisasi',
    'tanggalPinjam': '2026-10-05',
    'tanggalKembali': '2026-10-08',
    'status': 'disetujui',
    'catatan': '',
    'alasanPenolakan': null,
    'createdAt': '2026-10-01T10:00:00.000Z',
    'updatedAt': '2026-10-02T11:00:00.000Z',
    'isDeleted': false,
  };
}

Barang _barang() {
  return Barang(
    id: '11111111-1111-4111-8111-111111111111',
    nama: 'Proyektor Epson',
    kategori: KategoriBarang.elektronik,
    organisasi: 'HIMA Teknologi Informasi',
    kondisi: KondisiBarang.baik,
    deskripsi: 'Proyektor 3000 lumen',
    status: StatusBarang.tersedia,
    createdAt: DateTime.utc(2026, 10, 1, 8, 30),
    updatedAt: DateTime.utc(2026, 10, 2, 9, 15),
  );
}

Peminjaman _peminjaman() {
  return Peminjaman(
    id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    barangId: '11111111-1111-4111-8111-111111111111',
    barangNama: 'Proyektor Epson',
    peminjamNama: 'Rina Peminjam',
    peminjamNim: '23100001',
    organisasi: 'HIMA Teknologi Informasi',
    keperluan: 'Rapat organisasi',
    tanggalPinjam: DateTime(2026, 10, 5),
    tanggalKembali: DateTime(2026, 10, 8),
    status: StatusPeminjaman.menunggu,
    createdAt: DateTime.utc(2026, 10, 1, 10),
    updatedAt: DateTime.utc(2026, 10, 1, 10),
  );
}

/// Client yang tidak pernah menyelesaikan request, untuk menguji timeout.
class _ClientMacet extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return Completer<http.StreamedResponse>().future;
  }
}

void main() {
  test('health membaca status server dan waktu UTC', () async {
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/health');
        return http.Response(
          jsonEncode(<String, Object?>{
            'status': 'ok',
            'database': 'sipbar_cpl',
            'waktuServer': '2026-10-29T10:00:00.000Z',
            'zonaWaktu': '+00:00',
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);

    final HealthStatus health = await api.health();
    expect(health.database, 'sipbar_cpl');
    expect(health.zonaWaktu, '+00:00');
    expect(health.waktuServer, DateTime.utc(2026, 10, 29, 10));
  });

  test('getBarang memetakan JSON dan header X-Server-Time', () async {
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        expect(request.url.path, '/barang');
        expect(request.url.queryParameters.containsKey('since'), isFalse);
        expect(request.headers['Accept'], 'application/json');
        return http.Response(
          jsonEncode(<Object?>[_jsonBarang()]),
          200,
          headers: <String, String>{
            'X-Server-Time': '2026-10-29T10:00:00.000Z',
            'content-type': 'application/json',
          },
        );
      }),
    );
    addTearDown(api.close);

    final ApiPull<Barang> hasil = await api.getBarang();
    expect(hasil.data, hasLength(1));
    expect(hasil.data.single.nama, 'Proyektor Epson');
    expect(hasil.data.single.kategori, KategoriBarang.elektronik);
    expect(hasil.data.single.isSynced, isTrue);
    expect(hasil.data.single.isDeleted, isFalse);
    expect(hasil.waktuServer, DateTime.utc(2026, 10, 29, 10));
  });

  test('getBarang mengirim parameter since dalam UTC', () async {
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        expect(
          request.url.queryParameters['since'],
          '2026-10-01T00:00:00.000Z',
        );
        return http.Response(
          '[]',
          200,
          headers: <String, String>{
            'X-Server-Time': '2026-10-29T10:00:00.000Z',
          },
        );
      }),
    );
    addTearDown(api.close);

    final ApiPull<Barang> hasil = await api.getBarang(
      since: DateTime.utc(2026, 10, 1),
    );
    expect(hasil.data, isEmpty);
  });

  test('postBarang mengirim enum Title Case tanpa flag lokal', () async {
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/barang');
        final Map<String, Object?> body = Map<String, Object?>.from(
          jsonDecode(request.body) as Map,
        );
        expect(body['kategori'], 'Elektronik');
        expect(body['kondisi'], 'Baik');
        expect(body['status'], 'Tersedia');
        expect(body.containsKey('isSynced'), isFalse);
        expect(body.containsKey('isDeleted'), isFalse);
        return http.Response(jsonEncode(_jsonBarang()), 200);
      }),
    );
    addTearDown(api.close);

    final Barang hasil = await api.postBarang(_barang());
    expect(hasil.id, _barang().id);
    expect(hasil.isSynced, isTrue);
  });

  test('put dan delete memakai path serta method yang benar', () async {
    int panggilan = 0;
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        panggilan++;
        if (panggilan == 1) {
          expect(request.method, 'PUT');
          expect(request.url.path, '/barang/${_barang().id}');
          return http.Response(jsonEncode(_jsonBarang()), 200);
        }
        expect(request.method, 'DELETE');
        expect(request.url.path, '/barang/${_barang().id}');
        return http.Response(
          jsonEncode(<String, Object?>{
            'message': 'Barang dihapus (soft delete).',
            'id': _barang().id,
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);

    await api.putBarang(_barang());
    await api.deleteBarang(_barang().id);
    expect(panggilan, 2);
  });

  test('getPeminjaman membaca status dan tanggal', () async {
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        expect(request.url.path, '/peminjaman');
        return http.Response(
          jsonEncode(<Object?>[_jsonPeminjaman()]),
          200,
          headers: <String, String>{
            'X-Server-Time': '2026-10-29T10:00:00.000Z',
          },
        );
      }),
    );
    addTearDown(api.close);

    final ApiPull<Peminjaman> hasil = await api.getPeminjaman();
    expect(hasil.data.single.status, StatusPeminjaman.disetujui);
    expect(hasil.data.single.tanggalPinjam, DateTime(2026, 10, 5));
    expect(hasil.data.single.tanggalKembali, DateTime(2026, 10, 8));
    expect(hasil.data.single.alasanPenolakan, isNull);
    expect(hasil.data.single.isSynced, isTrue);
  });

  test('respons 409 dipetakan sebagai bentrok', () async {
    final ApiService api = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        expect(request.url.path, '/peminjaman');
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': 'bentrok',
            'message': 'Jadwal bentrok dengan peminjaman lain',
          }),
          409,
        );
      }),
    );
    addTearDown(api.close);

    await expectLater(
      api.postPeminjaman(_peminjaman()),
      throwsA(
        isA<ApiException>()
            .having((ApiException error) => error.bentrok, 'bentrok', isTrue)
            .having((ApiException error) => error.statusCode, 'status', 409)
            .having(
              (ApiException error) => error.message,
              'pesan',
              contains('bentrok'),
            ),
      ),
    );
  });

  test('timeout dan koneksi gagal menjadi ApiException jaringan', () async {
    final ApiService timeoutApi = ApiService(
      baseUrl: _baseUrl,
      client: _ClientMacet(),
      batasWaktu: const Duration(milliseconds: 10),
    );
    addTearDown(timeoutApi.close);
    await expectLater(
      timeoutApi.health(),
      throwsA(
        isA<ApiException>()
            .having((ApiException error) => error.jaringan, 'jaringan', isTrue)
            .having(
              (ApiException error) => error.message,
              'pesan',
              contains('tidak merespons'),
            ),
      ),
    );

    final ApiService putusApi = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        throw http.ClientException('koneksi putus');
      }),
    );
    addTearDown(putusApi.close);
    await expectLater(
      putusApi.health(),
      throwsA(
        isA<ApiException>().having(
          (ApiException error) => error.jaringan,
          'jaringan',
          isTrue,
        ),
      ),
    );
  });

  test('JSON rusak dan status non-2xx menghasilkan pesan aman', () async {
    final ApiService rusakApi = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        return http.Response('<html>bukan json</html>', 200);
      }),
    );
    addTearDown(rusakApi.close);
    await expectLater(rusakApi.getBarang(), throwsA(isA<ApiException>()));

    final ApiService gagalApi = ApiService(
      baseUrl: _baseUrl,
      client: MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': 'validasi',
            'message': 'nama wajib diisi.',
          }),
          400,
        );
      }),
    );
    addTearDown(gagalApi.close);
    await expectLater(
      gagalApi.postBarang(_barang()),
      throwsA(
        isA<ApiException>()
            .having((ApiException error) => error.statusCode, 'status', 400)
            .having(
              (ApiException error) => error.message,
              'pesan',
              'nama wajib diisi.',
            ),
      ),
    );
  });
}
