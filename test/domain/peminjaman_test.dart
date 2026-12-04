import 'package:flutter_test/flutter_test.dart';
import 'package:sipbar_cpl/domain/models/peminjaman.dart';

Peminjaman _contoh({StatusPeminjaman status = StatusPeminjaman.menunggu}) {
  return Peminjaman(
    id: 'pmj-1',
    barangId: 'brg-1',
    barangNama: 'Proyektor Epson',
    peminjamNama: 'Rina Peminjam',
    peminjamNim: '23100001',
    organisasi: 'HIMA Teknologi Informasi',
    keperluan: 'Rapat organisasi',
    tanggalPinjam: DateTime(2026, 10, 5),
    tanggalKembali: DateTime(2026, 10, 8),
    status: status,
    createdAt: DateTime(2026, 10, 1, 10),
    updatedAt: DateTime(2026, 10, 1, 10),
  );
}

void main() {
  group('Peminjaman.toMap / fromMap (Hive)', () {
    test('tanggal disimpan sebagai yyyy-MM-dd', () {
      final Map<String, Object?> map = _contoh().toMap();
      expect(map['tanggalPinjam'], '2026-10-05');
      expect(map['tanggalKembali'], '2026-10-08');
    });

    test('bolak-balik mempertahankan status dan tanggal', () {
      final Peminjaman asli = _contoh(status: StatusPeminjaman.disetujui);
      final Peminjaman hasil = Peminjaman.fromMap(asli.toMap());

      expect(hasil.id, asli.id);
      expect(hasil.barangNama, asli.barangNama);
      expect(hasil.status, StatusPeminjaman.disetujui);
      expect(hasil.tanggalPinjam, asli.tanggalPinjam);
      expect(hasil.tanggalKembali, asli.tanggalKembali);
      expect(hasil.alasanPenolakan, isNull);
    });

    test('alasan penolakan tetap tersimpan', () {
      final Peminjaman asli = _contoh(status: StatusPeminjaman.ditolak)
          .copyWith(alasanPenolakan: 'Barang sedang dipakai organisasi lain');
      expect(
        Peminjaman.fromMap(asli.toMap()).alasanPenolakan,
        'Barang sedang dipakai organisasi lain',
      );
    });

    test('semua status terbaca kembali dari database', () {
      for (final StatusPeminjaman status in StatusPeminjaman.values) {
        final Peminjaman hasil = Peminjaman.fromMap(
          _contoh(status: status).toMap(),
        );
        expect(hasil.status, status);
      }
    });

    test('payload API memakai tanggal dan status yang sesuai server', () {
      final Map<String, Object?> data = _contoh(
        status: StatusPeminjaman.disetujui,
      ).toApiJson();
      expect(data['tanggalPinjam'], '2026-10-05');
      expect(data['tanggalKembali'], '2026-10-08');
      expect(data['status'], 'disetujui');
      expect(data.containsKey('isSynced'), isFalse);
      expect(data.containsKey('isDeleted'), isFalse);
    });

    test('fromApiJson menandai tersinkron dan membaca alasan penolakan', () {
      final Peminjaman hasil = Peminjaman.fromApiJson(<String, Object?>{
        'id': 'pmj-1',
        'barangId': 'brg-1',
        'barangNama': 'Proyektor Epson',
        'peminjamNama': 'Rina Peminjam',
        'peminjamNim': '23100001',
        'organisasi': 'HIMA Teknologi Informasi',
        'keperluan': 'Rapat organisasi',
        'tanggalPinjam': '2026-10-05',
        'tanggalKembali': '2026-10-08',
        'status': 'ditolak',
        'catatan': '',
        'alasanPenolakan': 'Barang sedang dipakai.',
        'createdAt': '2026-10-01T03:00:00.000Z',
        'updatedAt': '2026-10-02T04:00:00.000Z',
        'isDeleted': false,
      });

      expect(hasil.status, StatusPeminjaman.ditolak);
      expect(hasil.alasanPenolakan, 'Barang sedang dipakai.');
      expect(hasil.isSynced, isTrue);
      expect(hasil.isDeleted, isFalse);
      expect(hasil.tanggalPinjam, DateTime(2026, 10, 5));
    });
  });

  test('label status berbahasa Indonesia', () {
    expect(StatusPeminjaman.menunggu.label, 'Menunggu');
    expect(StatusPeminjaman.bentrok.label, 'Jadwal Bentrok');
  });

  test('hanya status disetujui & dipinjam yang mengunci jadwal', () {
    final List<StatusPeminjaman> mengunci = StatusPeminjaman.values
        .where((StatusPeminjaman s) => s.mengunciJadwal)
        .toList();
    expect(mengunci, <StatusPeminjaman>[
      StatusPeminjaman.disetujui,
      StatusPeminjaman.dipinjam,
    ]);
  });

  test('sudahSelesai benar untuk status akhir', () {
    expect(StatusPeminjaman.ditolak.sudahSelesai, isTrue);
    expect(StatusPeminjaman.dibatalkan.sudahSelesai, isTrue);
    expect(StatusPeminjaman.dikembalikan.sudahSelesai, isTrue);
    expect(StatusPeminjaman.menunggu.sudahSelesai, isFalse);
  });
}
