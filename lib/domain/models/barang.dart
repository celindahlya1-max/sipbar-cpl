import '../../core/utils/app_failure.dart';

/// Kategori barang/ruangan yang tersedia di SIPBAR CPL.
enum KategoriBarang { elektronik, ruangan, perlengkapan }

/// Kondisi fisik barang saat terakhir diperiksa pengelola.
enum KondisiBarang { baik, cukup, rusak }

/// Status ketersediaan barang. Hanya berubah saat peminjaman diserahkan
/// (dipinjam) atau dikembalikan (tersedia).
enum StatusBarang { tersedia, dipinjam }

const Map<KategoriBarang, String> _labelKategori = <KategoriBarang, String>{
  KategoriBarang.elektronik: 'Elektronik',
  KategoriBarang.ruangan: 'Ruangan',
  KategoriBarang.perlengkapan: 'Perlengkapan',
};

const Map<KondisiBarang, String> _labelKondisi = <KondisiBarang, String>{
  KondisiBarang.baik: 'Baik',
  KondisiBarang.cukup: 'Cukup',
  KondisiBarang.rusak: 'Rusak',
};

const Map<StatusBarang, String> _labelStatusBarang = <StatusBarang, String>{
  StatusBarang.tersedia: 'Tersedia',
  StatusBarang.dipinjam: 'Dipinjam',
};

extension KategoriBarangLabel on KategoriBarang {
  /// Label yang ditampilkan ke pengguna (nilai di database tetap nama enum).
  String get label => _labelKategori[this] ?? name;
}

extension KondisiBarangLabel on KondisiBarang {
  String get label => _labelKondisi[this] ?? name;
}

extension StatusBarangLabel on StatusBarang {
  String get label => _labelStatusBarang[this] ?? name;
}

/// Mengubah teks dari Hive menjadi enum.
/// Nilai tak dikenal memakai nilai aman agar UI tidak crash karena data lama.
KategoriBarang kategoriBarangFromDb(String value) =>
    KategoriBarang.values.firstWhere(
      (KategoriBarang e) => e.name == value,
      orElse: () => KategoriBarang.perlengkapan,
    );

KondisiBarang kondisiBarangFromDb(String value) =>
    KondisiBarang.values.firstWhere(
      (KondisiBarang e) => e.name == value,
      orElse: () => KondisiBarang.baik,
    );

StatusBarang statusBarangFromDb(String value) => StatusBarang.values.firstWhere(
  (StatusBarang e) => e.name == value,
  orElse: () => StatusBarang.tersedia,
);

/// Mengubah enum API (Title Case) menjadi enum lokal.
/// Pencocokan tidak membedakan huruf besar/kecil agar aman terhadap variasi data.
KategoriBarang kategoriBarangFromApi(String value) =>
    KategoriBarang.values.firstWhere(
      (KategoriBarang e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => KategoriBarang.perlengkapan,
    );

KondisiBarang kondisiBarangFromApi(String value) =>
    KondisiBarang.values.firstWhere(
      (KondisiBarang e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => KondisiBarang.baik,
    );

StatusBarang statusBarangFromApi(String value) =>
    StatusBarang.values.firstWhere(
      (StatusBarang e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => StatusBarang.tersedia,
    );

/// Membaca boolean Hive. Versi lama menyimpan 0/1, jadi keduanya tetap diterima.
bool _bacaBoolean(Object? nilai) => nilai == true || nilai == 1 || nilai == '1';

/// Model barang atau ruangan inventaris organisasi.
class Barang {
  const Barang({
    required this.id,
    required this.nama,
    required this.kategori,
    required this.organisasi,
    required this.kondisi,
    required this.deskripsi,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.isSynced = false,
    this.isDeleted = false,
  });

  /// UUID yang dibuat di perangkat (sekaligus menjadi primary key server).
  final String id;
  final String nama;
  final KategoriBarang kategori;
  final String organisasi;
  final KondisiBarang kondisi;
  final String deskripsi;
  final StatusBarang status;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// false = perubahan belum dikirim ke REST API.
  final bool isSynced;

  /// true = ditandai hapus (soft delete) dan menunggu penghapusan di server.
  final bool isDeleted;

  /// Barang rusak tetap terdaftar, tetapi tidak boleh diajukan peminjaman.
  bool get dapatDipinjam =>
      !isDeleted &&
      status == StatusBarang.tersedia &&
      kondisi != KondisiBarang.rusak;

  /// Ringkasan ketersediaan untuk tombol/semantik.
  String get labelKetersediaan {
    if (isDeleted) {
      return 'Dihapus';
    }
    if (kondisi == KondisiBarang.rusak) {
      return 'Tidak dapat dipinjam (rusak)';
    }
    return status.label;
  }

  Barang copyWith({
    String? nama,
    KategoriBarang? kategori,
    String? organisasi,
    KondisiBarang? kondisi,
    String? deskripsi,
    StatusBarang? status,
    DateTime? updatedAt,
    bool? isSynced,
    bool? isDeleted,
  }) {
    return Barang(
      id: id,
      nama: nama ?? this.nama,
      kategori: kategori ?? this.kategori,
      organisasi: organisasi ?? this.organisasi,
      kondisi: kondisi ?? this.kondisi,
      deskripsi: deskripsi ?? this.deskripsi,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  /// Map untuk Hive. Boolean disimpan native sebagai true/false.
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'nama': nama,
      'kategori': kategori.name,
      'organisasi': organisasi,
      'kondisi': kondisi.name,
      'deskripsi': deskripsi,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'isSynced': isSynced,
      'isDeleted': isDeleted,
    };
  }

  /// Payload untuk REST API. Flag lokal tidak ikut dikirim.
  Map<String, Object?> toApiJson() {
    return <String, Object?>{
      'id': id,
      'nama': nama,
      'kategori': kategori.label,
      'organisasi': organisasi,
      'kondisi': kondisi.label,
      'deskripsi': deskripsi,
      'status': status.label,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory Barang.fromMap(Map<String, Object?> map) {
    final String? id = map['id'] as String?;
    if (id == null || id.isEmpty) {
      throw const AppFailure('Data barang tidak memiliki id.');
    }
    return Barang(
      id: id,
      nama: (map['nama'] as String?) ?? '',
      kategori: kategoriBarangFromDb((map['kategori'] as String?) ?? ''),
      organisasi: (map['organisasi'] as String?) ?? '',
      kondisi: kondisiBarangFromDb((map['kondisi'] as String?) ?? ''),
      deskripsi: (map['deskripsi'] as String?) ?? '',
      status: statusBarangFromDb((map['status'] as String?) ?? ''),
      createdAt: DateTime.parse(
        (map['createdAt'] as String?) ?? '1970-01-01T00:00:00.000',
      ),
      updatedAt: DateTime.parse(
        (map['updatedAt'] as String?) ?? '1970-01-01T00:00:00.000',
      ),
      isSynced: _bacaBoolean(map['isSynced']),
      isDeleted: _bacaBoolean(map['isDeleted']),
    );
  }

  /// Membaca satu baris JSON dari REST API.
  ///
  /// Timestamp server berformat UTC; diubah ke waktu lokal agar tampilan
  /// "terakhir diperbarui" tetap sesuai jam perangkat.
  factory Barang.fromApiJson(Map<String, Object?> json) {
    final String? id = json['id'] as String?;
    if (id == null || id.isEmpty) {
      throw const AppFailure('Data barang dari server tidak memiliki id.');
    }
    final DateTime cadangan = DateTime.fromMillisecondsSinceEpoch(0);
    final DateTime createdAt =
        DateTime.tryParse((json['createdAt'] as String?) ?? '')?.toLocal() ??
        cadangan;
    final DateTime updatedAt =
        DateTime.tryParse((json['updatedAt'] as String?) ?? '')?.toLocal() ??
        createdAt;
    return Barang(
      id: id,
      nama: (json['nama'] as String?) ?? '',
      kategori: kategoriBarangFromApi((json['kategori'] as String?) ?? ''),
      organisasi: (json['organisasi'] as String?) ?? '',
      kondisi: kondisiBarangFromApi((json['kondisi'] as String?) ?? ''),
      deskripsi: (json['deskripsi'] as String?) ?? '',
      status: statusBarangFromApi((json['status'] as String?) ?? ''),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isSynced: true,
      isDeleted: _bacaBoolean(json['isDeleted']),
    );
  }
}
