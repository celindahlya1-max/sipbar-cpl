import 'package:hive_ce_flutter/hive_flutter.dart';

import '../../core/utils/app_failure.dart';
import '../../core/utils/password_hasher.dart';
import '../../domain/models/barang.dart';
import '../../domain/models/peminjaman.dart';
import '../../domain/models/session.dart';

/// Cache lokal offline-first berbasis Hive.
///
/// Semua pembacaan aplikasi dilayani box lokal agar tetap berjalan tanpa
/// internet. Sinkronisasi ke REST API ditambahkan pada tahap berikutnya;
/// flag [Barang.isSynced] dan [Peminjaman.isSynced] menjadi penanda data yang
/// masih menunggu dikirim.
class HiveService {
  static const String boxBarang = 'barang';
  static const String boxPeminjaman = 'peminjaman';
  static const String boxUsers = 'users';
  static const String boxMeta = 'meta';

  static const String kunciSesi = 'sesi_aktif';
  static const String kunciLastSyncBarang = 'last_sync_barang';
  static const String kunciLastSyncPeminjaman = 'last_sync_peminjaman';

  /// Penanda bahwa data barang contoh sudah pernah ditanam di perangkat ini.
  /// Dengan penanda ini, barang yang sengaja dihapus pengguna tidak muncul lagi
  /// setiap aplikasi dibuka.
  static const String kunciSeedBarang = 'seed_barang_v1';

  Box<dynamic>? _barang;
  Box<dynamic>? _peminjaman;
  Box<dynamic>? _users;
  Box<dynamic>? _meta;

  bool get _sudahDibuka =>
      _barang != null && _peminjaman != null && _users != null && _meta != null;

  /// Membuka seluruh box. Panggil setelah `Hive.initFlutter()` (aplikasi) atau
  /// `Hive.init(path)` (test).
  Future<void> init() async {
    if (_sudahDibuka) {
      return;
    }
    _barang = await Hive.openBox<dynamic>(boxBarang);
    _peminjaman = await Hive.openBox<dynamic>(boxPeminjaman);
    _users = await Hive.openBox<dynamic>(boxUsers);
    _meta = await Hive.openBox<dynamic>(boxMeta);
    await _seedAkunDemo();
    await _seedBarangDemo();
  }

  Future<void> close() async {
    await Future.wait(<Future<void>>[
      if (_barang != null) _barang!.close(),
      if (_peminjaman != null) _peminjaman!.close(),
      if (_users != null) _users!.close(),
      if (_meta != null) _meta!.close(),
    ]);
    _barang = null;
    _peminjaman = null;
    _users = null;
    _meta = null;
  }

  Box<dynamic> _wajib(Box<dynamic>? box) {
    if (box == null || !box.isOpen) {
      throw StateError('HiveService belum diinisialisasi.');
    }
    return box;
  }

  Box<dynamic> get _boxBarang => _wajib(_barang);
  Box<dynamic> get _boxPeminjaman => _wajib(_peminjaman);
  Box<dynamic> get _boxUsers => _wajib(_users);
  Box<dynamic> get _boxMeta => _wajib(_meta);

  Iterable<Map<String, Object?>> _peta(Box<dynamic> box) sync* {
    for (final dynamic nilai in box.values) {
      if (nilai is Map) {
        yield Map<String, Object?>.from(nilai);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Akun demo & sesi
  // ---------------------------------------------------------------------------

  /// Akun bawaan agar aplikasi bisa didemokan tanpa server autentikasi.
  /// Kata sandi hanya untuk demo kampus, bukan produksi.
  static const List<Map<String, String>> _akunDemo = <Map<String, String>>[
    <String, String>{
      'id': 'user-peminjam-1',
      'nama': 'Rina Peminjam',
      'nim': '23100001',
      'email': 'rina@student.polnes.ac.id',
      'organisasi': 'HIMA Teknologi Informasi',
      'role': 'peminjam',
      'password': 'sipbar123',
    },
    <String, String>{
      'id': 'user-pengelola-1',
      'nama': 'Budi Pengelola',
      'nim': '23100002',
      'email': 'budi@student.polnes.ac.id',
      'organisasi': 'HIMA Teknologi Informasi',
      'role': 'pengelola',
      'password': 'sipbar123',
    },
  ];

  Future<void> _seedAkunDemo() async {
    if (_boxUsers.isNotEmpty) {
      return;
    }
    for (final Map<String, String> akun in _akunDemo) {
      final String nim = akun['nim'] ?? '';
      await _boxUsers.put(akun['id'], <String, Object?>{
        'id': akun['id'],
        'nama': akun['nama'],
        'nim': nim,
        'email': akun['email'],
        'organisasi': akun['organisasi'],
        'role': akun['role'],
        'passwordHash': PasswordHasher.hash(akun['password'] ?? '', salt: nim),
      });
    }
  }

  /// Barang contoh agar demo peminjaman bisa langsung dilakukan tanpa server.
  ///
  /// Id, nama, dan isi disamakan dengan `server/schema.sql` supaya saat
  /// sinkronisasi pertama data digabung (bukan diduplikasi). Barang contoh
  /// ditandai `isSynced: false` agar dikirim ke server lebih dulu sebelum
  /// peminjaman (server memakai foreign key `barangId`).
  static const List<Map<String, Object?>> _barangDemo = <Map<String, Object?>>[
    <String, Object?>{
      'id': '11111111-1111-4111-8111-111111111111',
      'nama': 'Proyektor Epson',
      'kategori': 'elektronik',
      'organisasi': 'HIMA Teknologi Informasi',
      'kondisi': 'baik',
      'deskripsi':
          'Proyektor Epson EB-X500, 3000 lumen, kabel HDMI, dan remote.',
      'status': 'tersedia',
    },
    <String, Object?>{
      'id': '22222222-2222-4222-8222-222222222222',
      'nama': 'Kamera Sony A6000',
      'kategori': 'elektronik',
      'organisasi': 'UKM Fotografi',
      'kondisi': 'baik',
      'deskripsi': 'Kamera mirrorless 24 MP dengan lensa kit 16-50 mm dan tas.',
      'status': 'tersedia',
    },
    <String, Object?>{
      'id': '33333333-3333-4333-8333-333333333333',
      'nama': 'Sound System Portable',
      'kategori': 'elektronik',
      'organisasi': 'UKM Musik',
      'kondisi': 'cukup',
      'deskripsi':
          'Speaker aktif 12 inci, microphone wireless, dan kabel daya.',
      'status': 'tersedia',
    },
    <String, Object?>{
      'id': '44444444-4444-4444-8444-444444444444',
      'nama': 'Ruang Sekretariat HIMA',
      'kategori': 'ruangan',
      'organisasi': 'HIMA Teknologi Informasi',
      'kondisi': 'baik',
      'deskripsi':
          'Ruang rapat ber-AC untuk 12 orang, meja, kursi, dan proyektor.',
      'status': 'tersedia',
    },
  ];

  /// Menanam barang contoh satu kali per perangkat.
  ///
  /// Dilewati bila penanda [kunciSeedBarang] sudah ada atau box barang sudah
  /// berisi data, sehingga data pengguna tidak tertimpa.
  Future<void> _seedBarangDemo() async {
    if (_boxMeta.get(kunciSeedBarang) != null || _boxBarang.isNotEmpty) {
      await _boxMeta.put(kunciSeedBarang, 'selesai');
      return;
    }
    final DateTime sekarang = DateTime.now();
    await _boxBarang.putAll(<String, dynamic>{
      for (final Map<String, Object?> barang in _barangDemo)
        (barang['id'] as String): <String, Object?>{
          ...barang,
          'createdAt': sekarang.toIso8601String(),
          'updatedAt': sekarang.toIso8601String(),
          'isSynced': false,
          'isDeleted': false,
        },
    });
    await _boxMeta.put(kunciSeedBarang, 'selesai');
  }

  Future<void> simpanSesi(Session sesi) {
    return _boxMeta.put(kunciSesi, sesi.toJson());
  }

  Future<Session?> ambilSesi() async {
    final Object? nilai = _boxMeta.get(kunciSesi);
    if (nilai is! String || nilai.isEmpty) {
      return null;
    }
    try {
      return Session.fromJson(nilai);
    } catch (_) {
      // Sesi rusak (misalnya format lama): perlakukan sebagai belum login.
      return null;
    }
  }

  Future<void> hapusSesi() => _boxMeta.delete(kunciSesi);

  /// Memeriksa NIM/email + kata sandi, lalu menyimpan sesi ke box `meta`.
  Future<Session> loginLokal({
    required String identifier,
    required String password,
  }) async {
    final String kunci = identifier.trim();
    if (kunci.isEmpty || password.isEmpty) {
      throw const AppFailure('NIM/email dan kata sandi wajib diisi.');
    }

    Map<String, Object?>? pengguna;
    final String kunciKecil = kunci.toLowerCase();
    for (final Map<String, Object?> baris in _peta(_boxUsers)) {
      final String nim = (baris['nim'] as String?) ?? '';
      final String email = ((baris['email'] as String?) ?? '').toLowerCase();
      if (nim == kunci || email == kunciKecil) {
        pengguna = baris;
        break;
      }
    }
    if (pengguna == null) {
      throw const AppFailure('Akun tidak ditemukan. Periksa NIM atau email.');
    }

    final String nim = (pengguna['nim'] as String?) ?? '';
    final String hashTersimpan = (pengguna['passwordHash'] as String?) ?? '';
    final bool cocok = PasswordHasher.verify(
      password,
      salt: nim,
      expectedHash: hashTersimpan,
    );
    if (!cocok) {
      throw const AppFailure('Kata sandi salah. Silakan coba lagi.');
    }

    final Session sesi = Session(
      userId: (pengguna['id'] as String?) ?? '',
      nama: (pengguna['nama'] as String?) ?? '',
      nim: nim,
      organisasi: (pengguna['organisasi'] as String?) ?? '',
      peran: peranFromDb((pengguna['role'] as String?) ?? ''),
      loginAt: DateTime.now(),
    );
    await simpanSesi(sesi);
    return sesi;
  }

  // ---------------------------------------------------------------------------
  // Barang
  // ---------------------------------------------------------------------------

  List<Barang> _daftarBarang() {
    return _peta(_boxBarang).map(Barang.fromMap).toList(growable: false);
  }

  /// Daftar barang aktif, terbaru diubah tampil lebih dulu.
  Future<List<Barang>> getDaftarBarang({
    String keyword = '',
    KategoriBarang? kategori,
  }) async {
    final String cari = keyword.trim().toLowerCase();
    final List<Barang> hasil =
        _daftarBarang()
            .where((Barang barang) => !barang.isDeleted)
            .where(
              (Barang barang) =>
                  cari.isEmpty ||
                  barang.nama.toLowerCase().contains(cari) ||
                  barang.organisasi.toLowerCase().contains(cari),
            )
            .where(
              (Barang barang) =>
                  kategori == null || barang.kategori == kategori,
            )
            .toList(growable: false)
          ..sort((Barang a, Barang b) {
            final int urutan = b.updatedAt.compareTo(a.updatedAt);
            return urutan != 0 ? urutan : a.id.compareTo(b.id);
          });
    return hasil;
  }

  Future<int> hitungBarang() async {
    return _daftarBarang().where((Barang barang) => !barang.isDeleted).length;
  }

  Future<Barang?> getBarangById(String id) async {
    final Object? nilai = _boxBarang.get(id);
    if (nilai is! Map) {
      return null;
    }
    return Barang.fromMap(Map<String, Object?>.from(nilai));
  }

  /// Seluruh baris barang, termasuk tombstone soft delete.
  ///
  /// Dipakai oleh sinkronisasi agar keputusan "sudah dihapus di server" tidak
  /// menghapus baris yang masih menunggu dikirim.
  Future<List<Barang>> getSemuaBarang({bool termasukTerhapus = true}) async {
    final List<Barang> hasil = _daftarBarang()
        .where((Barang item) => termasukTerhapus || !item.isDeleted)
        .toList(growable: false);
    return hasil;
  }

  Future<List<Barang>> getBarangBelumSinkron() async {
    return _daftarBarang()
        .where((Barang item) => !item.isSynced)
        .toList(growable: false);
  }

  Future<int> jumlahBarangBelumSinkron() async {
    return _daftarBarang().where((Barang item) => !item.isSynced).length;
  }

  Future<void> simpanBarang(Barang barang) {
    return _boxBarang.put(barang.id, barang.toMap());
  }

  Future<void> simpanSemuaBarang(Iterable<Barang> daftar) {
    return _boxBarang.putAll(<String, dynamic>{
      for (final Barang barang in daftar) barang.id: barang.toMap(),
    });
  }

  Future<void> hapusBarangLokal(String id) => _boxBarang.delete(id);

  // ---------------------------------------------------------------------------
  // Peminjaman
  // ---------------------------------------------------------------------------

  List<Peminjaman> _daftarPeminjaman() {
    return _peta(_boxPeminjaman)
        .map(Peminjaman.fromMap)
        .toList(growable: false);
  }

  Future<List<Peminjaman>> getDaftarPeminjaman({
    String? peminjamNim,
    String? barangId,
  }) async {
    final String? nim = peminjamNim?.trim();
    final List<Peminjaman> hasil =
        _daftarPeminjaman()
            .where((Peminjaman item) => !item.isDeleted)
            .where(
              (Peminjaman item) =>
                  nim == null || nim.isEmpty || item.peminjamNim == nim,
            )
            .where(
              (Peminjaman item) =>
                  barangId == null ||
                  barangId.isEmpty ||
                  item.barangId == barangId,
            )
            .toList(growable: false)
          ..sort((Peminjaman a, Peminjaman b) {
            final int urutan = b.updatedAt.compareTo(a.updatedAt);
            return urutan != 0 ? urutan : a.id.compareTo(b.id);
          });
    return hasil;
  }

  Future<Peminjaman?> getPeminjamanById(String id) async {
    final Object? nilai = _boxPeminjaman.get(id);
    if (nilai is! Map) {
      return null;
    }
    return Peminjaman.fromMap(Map<String, Object?>.from(nilai));
  }

  /// Seluruh baris peminjaman, termasuk tombstone soft delete.
  Future<List<Peminjaman>> getSemuaPeminjaman({
    bool termasukTerhapus = true,
  }) async {
    return _daftarPeminjaman()
        .where((Peminjaman item) => termasukTerhapus || !item.isDeleted)
        .toList(growable: false);
  }

  Future<List<Peminjaman>> getPeminjamanBelumSinkron() async {
    return _daftarPeminjaman()
        .where((Peminjaman item) => !item.isSynced)
        .toList(growable: false);
  }

  Future<int> jumlahPeminjamanBelumSinkron() async {
    return _daftarPeminjaman()
        .where((Peminjaman item) => !item.isSynced)
        .length;
  }

  Future<void> simpanPeminjaman(Peminjaman peminjaman) {
    return _boxPeminjaman.put(peminjaman.id, peminjaman.toMap());
  }

  Future<void> simpanSemuaPeminjaman(Iterable<Peminjaman> daftar) {
    return _boxPeminjaman.putAll(<String, dynamic>{
      for (final Peminjaman item in daftar) item.id: item.toMap(),
    });
  }

  Future<void> hapusPeminjamanLokal(String id) => _boxPeminjaman.delete(id);

  // ---------------------------------------------------------------------------
  // Metadata sinkronisasi
  // ---------------------------------------------------------------------------

  Future<void> simpanMeta(String kunci, String nilai) {
    return _boxMeta.put(kunci, nilai);
  }

  Future<String?> ambilMeta(String kunci) async {
    final Object? nilai = _boxMeta.get(kunci);
    return nilai is String && nilai.isNotEmpty ? nilai : null;
  }

  Future<void> hapusMeta(String kunci) => _boxMeta.delete(kunci);

  Future<void> simpanLastSyncBarang(DateTime waktu) {
    return simpanMeta(kunciLastSyncBarang, waktu.toUtc().toIso8601String());
  }

  Future<DateTime?> ambilLastSyncBarang() => _ambilWaktu(kunciLastSyncBarang);

  Future<void> simpanLastSyncPeminjaman(DateTime waktu) {
    return simpanMeta(kunciLastSyncPeminjaman, waktu.toUtc().toIso8601String());
  }

  Future<DateTime?> ambilLastSyncPeminjaman() =>
      _ambilWaktu(kunciLastSyncPeminjaman);

  Future<DateTime?> _ambilWaktu(String kunci) async {
    final String? teks = await ambilMeta(kunci);
    if (teks == null) {
      return null;
    }
    return DateTime.tryParse(teks)?.toUtc();
  }

  /// Jumlah baris lokal yang belum berhasil dikirim ke server.
  Future<int> jumlahBelumSinkron() async {
    final int barang = _daftarBarang()
        .where((Barang item) => !item.isSynced)
        .length;
    final int peminjaman = _daftarPeminjaman()
        .where((Peminjaman item) => !item.isSynced)
        .length;
    return barang + peminjaman;
  }
}
