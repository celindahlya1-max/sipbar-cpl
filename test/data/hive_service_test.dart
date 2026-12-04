import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:sipbar_cpl/core/utils/app_failure.dart';
import 'package:sipbar_cpl/data/services/hive_service.dart';
import 'package:sipbar_cpl/domain/models/barang.dart';
import 'package:sipbar_cpl/domain/models/peminjaman.dart';
import 'package:sipbar_cpl/domain/models/session.dart';

Barang _barang({
  String id = 'brg-1',
  String nama = 'Proyektor Epson',
  KategoriBarang kategori = KategoriBarang.elektronik,
  DateTime? updatedAt,
  bool isSynced = false,
  bool isDeleted = false,
}) {
  final DateTime waktu = updatedAt ?? DateTime(2026, 10, 1);
  return Barang(
    id: id,
    nama: nama,
    kategori: kategori,
    organisasi: 'HIMA Teknologi Informasi',
    kondisi: KondisiBarang.baik,
    deskripsi: 'Deskripsi $nama',
    status: StatusBarang.tersedia,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: waktu,
    isSynced: isSynced,
    isDeleted: isDeleted,
  );
}

Peminjaman _peminjaman({
  String id = 'pmj-1',
  String nim = '23100001',
  bool isSynced = false,
}) {
  return Peminjaman(
    id: id,
    barangId: 'brg-1',
    barangNama: 'Proyektor Epson',
    peminjamNama: 'Rina Peminjam',
    peminjamNim: nim,
    organisasi: 'HIMA Teknologi Informasi',
    keperluan: 'Rapat organisasi',
    tanggalPinjam: DateTime(2026, 10, 5),
    tanggalKembali: DateTime(2026, 10, 8),
    status: StatusPeminjaman.menunggu,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
    isSynced: isSynced,
  );
}

void main() {
  late Directory folder;
  late HiveService layanan;

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('sipbar_hive_test_');
    Hive.init(folder.path);
    layanan = HiveService();
    await layanan.init();
  });

  setUp(() async {
    // Akun demo sengaja tidak dihapus agar setiap test tetap bisa login.
    for (final String nama in <String>[
      HiveService.boxBarang,
      HiveService.boxPeminjaman,
      HiveService.boxMeta,
    ]) {
      await Hive.box<dynamic>(nama).clear();
    }
  });

  tearDownAll(() async {
    await layanan.close();
    await folder.delete(recursive: true);
  });

  test('init membuka empat box dan menyiapkan akun demo', () async {
    expect(Hive.box<dynamic>(HiveService.boxBarang).isOpen, isTrue);
    expect(Hive.box<dynamic>(HiveService.boxPeminjaman).isOpen, isTrue);
    expect(Hive.box<dynamic>(HiveService.boxUsers).length, 2);
    expect(await layanan.hitungBarang(), 0);
    expect(await layanan.getDaftarPeminjaman(), isEmpty);
  });

  test('login akun demo pengelola berhasil dan sesi tersimpan', () async {
    final Session sesi = await layanan.loginLokal(
      identifier: '23100002',
      password: 'sipbar123',
    );

    expect(sesi.peran, PeranPengguna.pengelola);
    expect(sesi.nama, 'Budi Pengelola');
    expect(sesi.nim, '23100002');

    final Session? tersimpan = await layanan.ambilSesi();
    expect(tersimpan, isNotNull);
    expect(tersimpan!.userId, sesi.userId);
    expect(tersimpan.peran, PeranPengguna.pengelola);
  });

  test('login memakai email juga diterima tanpa membedakan kapital', () async {
    final Session sesi = await layanan.loginLokal(
      identifier: 'RINA@student.polnes.ac.id',
      password: 'sipbar123',
    );
    expect(sesi.peran, PeranPengguna.peminjam);
  });

  test(
    'kata sandi salah dan akun tak dikenal menghasilkan AppFailure',
    () async {
      await expectLater(
        layanan.loginLokal(identifier: '23100001', password: 'salah'),
        throwsA(
          isA<AppFailure>().having(
            (AppFailure gagal) => gagal.message,
            'pesan',
            contains('Kata sandi salah'),
          ),
        ),
      );
      expect(await layanan.ambilSesi(), isNull);

      await expectLater(
        layanan.loginLokal(identifier: '99999999', password: 'sipbar123'),
        throwsA(isA<AppFailure>()),
      );
      expect(await layanan.ambilSesi(), isNull);
    },
  );

  test('logout menghapus sesi dan sesi rusak dianggap belum login', () async {
    await layanan.loginLokal(identifier: '23100001', password: 'sipbar123');
    expect(await layanan.ambilSesi(), isNotNull);

    await layanan.hapusSesi();
    expect(await layanan.ambilSesi(), isNull);

    await layanan.simpanMeta(HiveService.kunciSesi, '{bukan-json');
    expect(await layanan.ambilSesi(), isNull);
  });

  test('filter keyword, kategori, soft delete, dan urutan barang', () async {
    await layanan.simpanSemuaBarang(<Barang>[
      _barang(updatedAt: DateTime(2026, 10, 1)),
      _barang(
        id: 'brg-2',
        nama: 'Kamera Sony',
        updatedAt: DateTime(2026, 10, 3),
      ),
      _barang(
        id: 'brg-3',
        nama: 'Ruang Rapat',
        kategori: KategoriBarang.ruangan,
        updatedAt: DateTime(2026, 10, 2),
      ),
      _barang(
        id: 'brg-4',
        nama: 'Barang Terhapus',
        updatedAt: DateTime(2026, 10, 4),
        isDeleted: true,
      ),
    ]);

    final List<Barang> semua = await layanan.getDaftarBarang();
    expect(semua.map((Barang item) => item.id), <String>[
      'brg-2',
      'brg-3',
      'brg-1',
    ]);
    expect(await layanan.hitungBarang(), 3);

    final List<Barang> cari = await layanan.getDaftarBarang(keyword: 'kamera');
    expect(cari.map((Barang item) => item.id), <String>['brg-2']);

    final List<Barang> elektronik = await layanan.getDaftarBarang(
      kategori: KategoriBarang.elektronik,
    );
    expect(elektronik.length, 2);

    expect((await layanan.getBarangById('brg-2'))?.nama, 'Kamera Sony');
    await layanan.hapusBarangLokal('brg-2');
    expect(await layanan.getBarangById('brg-2'), isNull);
  });

  test(
    'peminjaman tersimpan, terfilter, dan dihitung sebagai pending',
    () async {
      await layanan.simpanBarang(_barang());
      await layanan.simpanPeminjaman(_peminjaman());
      await layanan.simpanPeminjaman(_peminjaman(id: 'pmj-2', nim: '23100002'));
      await layanan.simpanPeminjaman(
        _peminjaman(id: 'pmj-3').copyWith(isDeleted: true),
      );

      final List<Peminjaman> semua = await layanan.getDaftarPeminjaman();
      expect(semua.length, 2);
      expect(
        (await layanan.getDaftarPeminjaman(peminjamNim: '23100002')).single.id,
        'pmj-2',
      );
      // Termasuk pmj-3 yang menunggu dihapus, karena server belum menerima DELETE.
      expect(await layanan.jumlahBelumSinkron(), 4);

      await layanan.simpanPeminjaman(
        (await layanan.getPeminjamanById('pmj-1'))!.copyWith(isSynced: true),
      );
      await layanan.simpanBarang(_barang(isSynced: true));
      expect(await layanan.jumlahBelumSinkron(), 2);
    },
  );

  test('metadata lastSync disimpan sebagai UTC', () async {
    expect(await layanan.ambilLastSyncBarang(), isNull);
    final DateTime waktu = DateTime.utc(2026, 10, 29, 12, 30);
    await layanan.simpanLastSyncBarang(waktu);
    await layanan.simpanLastSyncPeminjaman(waktu);

    expect(await layanan.ambilLastSyncBarang(), waktu);
    expect(await layanan.ambilLastSyncPeminjaman(), waktu);
  });
}
