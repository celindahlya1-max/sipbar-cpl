import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:sipbar_cpl/data/services/hive_service.dart';
import 'package:sipbar_cpl/domain/models/barang.dart';

void main() {
  late Directory folder;

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('sipbar_seed_test_');
    Hive.init(folder.path);
  });

  tearDownAll(() async {
    await Hive.close();
    await folder.delete(recursive: true);
  });

  test('init menanam empat barang demo satu kali saja', () async {
    final HiveService layanan = HiveService();
    await layanan.init();

    final List<Barang> daftar = await layanan.getDaftarBarang();
    expect(daftar, hasLength(4));
    expect(
      daftar.map((Barang item) => item.nama),
      containsAll(<String>[
        'Proyektor Epson',
        'Kamera Sony A6000',
        'Sound System Portable',
        'Ruang Sekretariat HIMA',
      ]),
    );
    expect(
      daftar.map((Barang item) => item.id),
      containsAll(<String>[
        '11111111-1111-4111-8111-111111111111',
        '22222222-2222-4222-8222-222222222222',
      ]),
    );
    expect(
      daftar.every((Barang item) => item.status == StatusBarang.tersedia),
      isTrue,
    );
    expect(daftar.every((Barang item) => !item.isDeleted), isTrue);
    // Dikirim ke server lebih dulu agar peminjaman tidak melanggar foreign key.
    expect(daftar.every((Barang item) => !item.isSynced), isTrue);
    expect(await layanan.jumlahBarangBelumSinkron(), 4);

    // Buka ulang aplikasi: data tidak boleh bertambah atau terduplikasi.
    await layanan.close();
    final HiveService layananKedua = HiveService();
    await layananKedua.init();
    expect(await layananKedua.hitungBarang(), 4);

    // Pengguna menghapus semua barang: seed tidak boleh muncul kembali.
    await Hive.box<dynamic>(HiveService.boxBarang).clear();
    await layananKedua.close();
    final HiveService layananKetiga = HiveService();
    await layananKetiga.init();
    expect(await layananKetiga.hitungBarang(), 0);
    await layananKetiga.close();
  });
}
