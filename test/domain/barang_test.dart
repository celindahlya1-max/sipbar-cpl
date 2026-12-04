import 'package:flutter_test/flutter_test.dart';
import 'package:sipbar_cpl/domain/models/barang.dart';

Barang _contoh() {
  return Barang(
    id: 'brg-1',
    nama: 'Proyektor Epson',
    kategori: KategoriBarang.elektronik,
    organisasi: 'HIMA Teknologi Informasi',
    kondisi: KondisiBarang.baik,
    deskripsi: 'Proyektor 3000 lumen',
    status: StatusBarang.tersedia,
    createdAt: DateTime(2026, 10, 1, 8, 30),
    updatedAt: DateTime(2026, 10, 2, 9, 15),
  );
}

void main() {
  group('Barang.toMap / fromMap (Hive)', () {
    test('bolak-balik mempertahankan seluruh nilai', () {
      final Barang asli = _contoh();
      final Barang hasil = Barang.fromMap(asli.toMap());

      expect(hasil.id, asli.id);
      expect(hasil.nama, asli.nama);
      expect(hasil.kategori, asli.kategori);
      expect(hasil.kondisi, asli.kondisi);
      expect(hasil.status, asli.status);
      expect(hasil.createdAt, asli.createdAt);
      expect(hasil.updatedAt, asli.updatedAt);
      expect(hasil.isSynced, isFalse);
      expect(hasil.isDeleted, isFalse);
    });

    test('boolean disimpan native sebagai true/false', () {
      final Map<String, Object?> map = _contoh().toMap();
      expect(map['isSynced'], isFalse);
      expect(map['isDeleted'], isFalse);
      expect(map['kategori'], 'elektronik');
    });

    test('fromMap tetap membaca data lama 0/1', () {
      final Map<String, Object?> map = _contoh().toMap()
        ..['isSynced'] = 1
        ..['isDeleted'] = 0;
      expect(Barang.fromMap(map).isSynced, isTrue);
    });

    test('nilai enum tak dikenal memakai fallback tanpa crash', () {
      final Map<String, Object?> map = _contoh().toMap()
        ..['kategori'] = 'tidak-dikenal'
        ..['kondisi'] = 'entah'
        ..['status'] = '???';
      final Barang hasil = Barang.fromMap(map);

      expect(hasil.kategori, KategoriBarang.perlengkapan);
      expect(hasil.kondisi, KondisiBarang.baik);
      expect(hasil.status, StatusBarang.tersedia);
    });

    test('payload API memakai enum Title Case tanpa flag lokal', () {
      final Map<String, Object?> data = _contoh().toApiJson();
      expect(data['kategori'], 'Elektronik');
      expect(data['kondisi'], 'Baik');
      expect(data['status'], 'Tersedia');
      expect(data.containsKey('isSynced'), isFalse);
      expect(data.containsKey('isDeleted'), isFalse);
      expect(data['createdAt'], endsWith('Z'));
    });

    test('fromApiJson menandai tersinkron dan membaca isDeleted', () {
      final Barang hasil = Barang.fromApiJson(<String, Object?>{
        'id': 'brg-1',
        'nama': 'Proyektor Epson',
        'kategori': 'Elektronik',
        'organisasi': 'HIMA Teknologi Informasi',
        'kondisi': 'Cukup',
        'deskripsi': 'Proyektor 3000 lumen',
        'status': 'Dipinjam',
        'createdAt': '2026-10-01T01:30:00.000Z',
        'updatedAt': '2026-10-02T02:15:00.000Z',
        'isDeleted': true,
      });

      expect(hasil.kategori, KategoriBarang.elektronik);
      expect(hasil.kondisi, KondisiBarang.cukup);
      expect(hasil.status, StatusBarang.dipinjam);
      expect(hasil.isSynced, isTrue);
      expect(hasil.isDeleted, isTrue);
      expect(hasil.createdAt.toUtc(), DateTime.utc(2026, 10, 1, 1, 30));
    });
  });

  test('copyWith mengganti field yang diminta saja', () {
    final Barang asli = _contoh();
    final Barang ubah = asli.copyWith(
      nama: 'Proyektor Epson EB-X500',
      status: StatusBarang.dipinjam,
      updatedAt: DateTime(2026, 10, 3),
    );

    expect(ubah.id, asli.id);
    expect(ubah.nama, 'Proyektor Epson EB-X500');
    expect(ubah.status, StatusBarang.dipinjam);
    expect(ubah.createdAt, asli.createdAt);
    expect(ubah.kondisi, asli.kondisi);
  });

  test('label enum berbahasa Indonesia', () {
    expect(KategoriBarang.elektronik.label, 'Elektronik');
    expect(KondisiBarang.rusak.label, 'Rusak');
    expect(StatusBarang.dipinjam.label, 'Dipinjam');
  });
}
