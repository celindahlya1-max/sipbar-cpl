import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sipbar_cpl/app_sipbar.dart';
import 'package:sipbar_cpl/data/providers.dart';
import 'package:sipbar_cpl/data/repositories/sipbar_repository.dart';
import 'package:sipbar_cpl/domain/models/barang.dart';
import 'package:sipbar_cpl/domain/models/peminjaman.dart';
import 'package:sipbar_cpl/domain/models/session.dart';
import 'package:sipbar_cpl/domain/models/statistik_inventaris.dart';
import 'package:sipbar_cpl/domain/models/sync_outcome.dart';

/// Repository palsu: menggantikan Hive/API agar widget test bisa memverifikasi
/// guard router dan tampilan layar tanpa plugin platform.
class _RepositoryPalsu implements SipbarRepository {
  _RepositoryPalsu({this.sesi, this.daftarBarang = const <Barang>[]});

  final Session? sesi;
  final List<Barang> daftarBarang;

  @override
  bool get modeLokal => true;

  @override
  Future<List<Barang>> getDaftarBarang({
    String keyword = '',
    KategoriBarang? kategori,
  }) async {
    return daftarBarang;
  }

  @override
  Future<int> hitungBarang() async => daftarBarang.length;

  @override
  Future<Barang?> getBarangById(String id) async {
    for (final Barang item in daftarBarang) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<StatistikInventaris> statistikInventaris() async {
    final int tersedia = daftarBarang
        .where((Barang item) => item.status == StatusBarang.tersedia)
        .length;
    return StatistikInventaris(
      totalBarang: daftarBarang.length,
      tersedia: tersedia,
      dipinjam: daftarBarang.length - tersedia,
      menunggu: 0,
      disetujui: 0,
      sedangDipinjam: 0,
      terlambat: 0,
      belumSinkron: 0,
    );
  }

  @override
  Future<void> simpanBarang(Barang barang) async {}

  @override
  Future<void> hapusBarang(String id) async {}

  @override
  Future<List<Peminjaman>> getDaftarPeminjaman({
    String? peminjamNim,
    String? barangId,
  }) async {
    return const <Peminjaman>[];
  }

  @override
  Future<Peminjaman?> getPeminjamanById(String id) async => null;

  @override
  Future<void> simpanPeminjaman(Peminjaman peminjaman) async {}

  @override
  Future<void> ubahStatusPeminjaman({
    required String id,
    required StatusPeminjaman status,
    String? alasan,
    DateTime? tanggalPinjam,
    DateTime? tanggalKembali,
    String? keperluan,
    String? catatan,
  }) async {}

  @override
  Future<void> batalkanPeminjaman(String id, {String? alasan}) async {}

  @override
  Future<void> hapusPeminjaman(String id) async {}

  @override
  Future<bool> cekBentrok({
    required String barangId,
    required DateTime tanggalPinjam,
    required DateTime tanggalKembali,
    String? kecualiId,
  }) async {
    return false;
  }

  @override
  Future<SyncOutcome> sinkronkan() async {
    return const SyncOutcome(offline: true, pesan: 'Mode lokal');
  }

  @override
  Future<DateTime?> ambilLastSync() async => null;

  @override
  Future<int> jumlahBelumSinkron() async => 0;

  @override
  Future<Session> login({
    required String identifier,
    required String password,
  }) async {
    final Session? akun = sesi;
    if (akun == null) {
      throw StateError('Tidak ada akun pada repository palsu.');
    }
    return akun;
  }

  @override
  Future<Session?> ambilSesi() async => sesi;

  @override
  Future<void> logout() async {}
}

Session _sesi(PeranPengguna peran) {
  return Session(
    userId: 'user-1',
    nama: peran == PeranPengguna.pengelola ? 'Budi Pengelola' : 'Rina Peminjam',
    nim: peran == PeranPengguna.pengelola ? '23100002' : '23100001',
    organisasi: 'HIMA Teknologi Informasi',
    peran: peran,
    loginAt: DateTime(2026, 10, 29),
  );
}

/// Router butuh beberapa frame untuk menyelesaikan pembacaan sesi + transisi;
/// `pumpAndSettle` tidak dipakai karena ada indikator loading yang beranimasi
/// terus menerus.
Future<void> _stabilkan(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('tanpa sesi, pengguna diarahkan ke layar login', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(_RepositoryPalsu())],
        child: const SipbarApp(),
      ),
    );
    await _stabilkan(tester);

    expect(find.text('Masuk SIPBAR CPL'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);
    expect(find.text('Offline-first'), findsOneWidget);
  });

  testWidgets('peminjam yang sudah login melihat beranda dengan empty state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(
            _RepositoryPalsu(sesi: _sesi(PeranPengguna.peminjam)),
          ),
        ],
        child: const SipbarApp(),
      ),
    );
    await _stabilkan(tester);

    expect(find.text('SIPBAR CPL'), findsOneWidget);
    expect(find.text('Halo, Rina Peminjam'), findsOneWidget);
    expect(find.text('Belum ada barang'), findsOneWidget);
  });

  testWidgets('pengelola yang sudah login langsung ke dashboard', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(
            _RepositoryPalsu(sesi: _sesi(PeranPengguna.pengelola)),
          ),
        ],
        child: const SipbarApp(),
      ),
    );
    await _stabilkan(tester);

    expect(find.text('Dashboard Pengelola'), findsOneWidget);
    expect(find.text('Halo, Budi Pengelola'), findsOneWidget);
    expect(find.text('Total Barang'), findsOneWidget);
  });

  testWidgets('barang dari repository tampil sebagai kartu di beranda', (
    WidgetTester tester,
  ) async {
    final Barang proyektor = Barang(
      id: 'brg-1',
      nama: 'Proyektor Epson',
      kategori: KategoriBarang.elektronik,
      organisasi: 'HIMA Teknologi Informasi',
      kondisi: KondisiBarang.baik,
      deskripsi: 'Proyektor 3000 lumen',
      status: StatusBarang.tersedia,
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(
            _RepositoryPalsu(
              sesi: _sesi(PeranPengguna.peminjam),
              daftarBarang: <Barang>[proyektor],
            ),
          ),
        ],
        child: const SipbarApp(),
      ),
    );
    await _stabilkan(tester);

    expect(find.text('Proyektor Epson'), findsOneWidget);
    expect(find.text('Tersedia'), findsOneWidget);
    expect(find.text('Kondisi Baik'), findsOneWidget);
    expect(find.text('Belum ada barang'), findsNothing);
  });
}
