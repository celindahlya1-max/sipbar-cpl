import '../../core/utils/app_failure.dart';
import '../../core/utils/date_helper.dart';

/// Status pengajuan peminjaman.
///
/// `bentrok` bukan keputusan pengelola, melainkan hasil validasi server saat
/// jadwal yang diajukan sudah terpakai. Setelah berstatus `bentrok`, peminjam
/// wajib mengubah tanggal agar kembali menjadi `menunggu`.
enum StatusPeminjaman {
  menunggu,
  disetujui,
  dipinjam,
  dikembalikan,
  ditolak,
  dibatalkan,
  bentrok,
}

const Map<StatusPeminjaman, String> _labelStatus = <StatusPeminjaman, String>{
  StatusPeminjaman.menunggu: 'Menunggu',
  StatusPeminjaman.disetujui: 'Disetujui',
  StatusPeminjaman.dipinjam: 'Dipinjam',
  StatusPeminjaman.dikembalikan: 'Dikembalikan',
  StatusPeminjaman.ditolak: 'Ditolak',
  StatusPeminjaman.dibatalkan: 'Dibatalkan',
  StatusPeminjaman.bentrok: 'Jadwal Bentrok',
};

extension StatusPeminjamanLabel on StatusPeminjaman {
  String get label => _labelStatus[this] ?? name;

  /// Status akhir: pengajuan tidak dapat diubah lagi oleh peminjam.
  bool get sudahSelesai =>
      this == StatusPeminjaman.ditolak ||
      this == StatusPeminjaman.dibatalkan ||
      this == StatusPeminjaman.dikembalikan;

  /// Status yang mengunci slot jadwal barang (dipakai validasi bentrok).
  bool get mengunciJadwal =>
      this == StatusPeminjaman.disetujui || this == StatusPeminjaman.dipinjam;
}

StatusPeminjaman statusPeminjamanFromDb(String value) =>
    StatusPeminjaman.values.firstWhere(
      (StatusPeminjaman e) => e.name == value,
      orElse: () => StatusPeminjaman.menunggu,
    );

/// Membaca boolean Hive. Nilai 0/1 dari data lama tetap didukung.
bool _bacaBoolean(Object? nilai) => nilai == true || nilai == 1 || nilai == '1';

/// Timestamp API berformat ISO UTC; ubah ke waktu lokal untuk tampilan.
DateTime _waktuLokalDariApi(Object? nilai, DateTime cadangan) {
  final String? teks = nilai as String?;
  if (teks == null || teks.isEmpty) {
    return cadangan;
  }
  return DateTime.tryParse(teks)?.toLocal() ?? cadangan;
}

/// Model pengajuan peminjaman barang/ruangan.
class Peminjaman {
  const Peminjaman({
    required this.id,
    required this.barangId,
    required this.barangNama,
    required this.peminjamNama,
    required this.peminjamNim,
    required this.organisasi,
    required this.keperluan,
    required this.tanggalPinjam,
    required this.tanggalKembali,
    required this.status,
    this.catatan = '',
    this.alasanPenolakan,
    required this.createdAt,
    required this.updatedAt,
    this.isSynced = false,
    this.isDeleted = false,
    this.sudahDiServer = false,
  });

  final String id;
  final String barangId;

  /// Salinan nama barang saat pengajuan dibuat, supaya riwayat tetap terbaca
  /// walau barang diubah namanya atau dihapus pengelola.
  final String barangNama;

  final String peminjamNama;
  final String peminjamNim;
  final String organisasi;
  final String keperluan;
  final DateTime tanggalPinjam;
  final DateTime tanggalKembali;
  final StatusPeminjaman status;
  final String catatan;
  final String? alasanPenolakan;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSynced;
  final bool isDeleted;

  /// true bila baris ini pernah ada di server. Dipakai saat sinkronisasi untuk
  /// memilih POST (baru, server wajib memeriksa bentrok) atau PUT (perubahan).
  final bool sudahDiServer;

  /// Barang dianggap terlambat bila belum kembali melewati tanggal kembali.
  bool get terlambat =>
      status == StatusPeminjaman.dipinjam &&
      DateHelper.dateOnly(tanggalKembali).isBefore(DateHelper.today());

  bool get dapatDiubahJadwal =>
      status == StatusPeminjaman.menunggu || status == StatusPeminjaman.bentrok;

  bool get dapatDibatalkan =>
      status == StatusPeminjaman.menunggu ||
      status == StatusPeminjaman.bentrok ||
      status == StatusPeminjaman.disetujui;

  bool get dapatDisetujui => status == StatusPeminjaman.menunggu;
  bool get dapatDitolak => status == StatusPeminjaman.menunggu;
  bool get dapatDiserahkan => status == StatusPeminjaman.disetujui;
  bool get dapatDikembalikan => status == StatusPeminjaman.dipinjam;

  /// Status yang menandakan pengajuan masih menunggu tindakan pengelola.
  bool get perluTindakan => status == StatusPeminjaman.menunggu;

  Peminjaman copyWith({
    String? barangId,
    String? barangNama,
    String? peminjamNama,
    String? peminjamNim,
    String? organisasi,
    String? keperluan,
    DateTime? tanggalPinjam,
    DateTime? tanggalKembali,
    StatusPeminjaman? status,
    String? catatan,
    String? alasanPenolakan,
    bool bersihkanAlasan = false,
    DateTime? updatedAt,
    bool? isSynced,
    bool? isDeleted,
    bool? sudahDiServer,
  }) {
    return Peminjaman(
      id: id,
      barangId: barangId ?? this.barangId,
      barangNama: barangNama ?? this.barangNama,
      peminjamNama: peminjamNama ?? this.peminjamNama,
      peminjamNim: peminjamNim ?? this.peminjamNim,
      organisasi: organisasi ?? this.organisasi,
      keperluan: keperluan ?? this.keperluan,
      tanggalPinjam: tanggalPinjam ?? this.tanggalPinjam,
      tanggalKembali: tanggalKembali ?? this.tanggalKembali,
      status: status ?? this.status,
      catatan: catatan ?? this.catatan,
      alasanPenolakan: bersihkanAlasan
          ? null
          : (alasanPenolakan ?? this.alasanPenolakan),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
      isDeleted: isDeleted ?? this.isDeleted,
      sudahDiServer: sudahDiServer ?? this.sudahDiServer,
    );
  }

  /// Map untuk Hive: tanggal `yyyy-MM-dd`, boolean native.
  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'barangId': barangId,
      'barangNama': barangNama,
      'peminjamNama': peminjamNama,
      'peminjamNim': peminjamNim,
      'organisasi': organisasi,
      'keperluan': keperluan,
      'tanggalPinjam': DateHelper.toIsoDate(tanggalPinjam),
      'tanggalKembali': DateHelper.toIsoDate(tanggalKembali),
      'status': status.name,
      'catatan': catatan,
      'alasanPenolakan': alasanPenolakan,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'isSynced': isSynced,
      'isDeleted': isDeleted,
      'sudahDiServer': sudahDiServer,
    };
  }

  /// Payload untuk REST API. Status sudah memakai nama enum server (huruf kecil).
  Map<String, Object?> toApiJson() {
    return <String, Object?>{
      'id': id,
      'barangId': barangId,
      'barangNama': barangNama,
      'peminjamNama': peminjamNama,
      'peminjamNim': peminjamNim,
      'organisasi': organisasi,
      'keperluan': keperluan,
      'tanggalPinjam': DateHelper.toIsoDate(tanggalPinjam),
      'tanggalKembali': DateHelper.toIsoDate(tanggalKembali),
      'status': status.name,
      'catatan': catatan,
      'alasanPenolakan': alasanPenolakan,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory Peminjaman.fromMap(Map<String, Object?> map) {
    final String? id = map['id'] as String?;
    if (id == null || id.isEmpty) {
      throw const AppFailure('Data peminjaman tidak memiliki id.');
    }
    final DateTime cadangan = DateTime.fromMillisecondsSinceEpoch(0);
    return Peminjaman(
      id: id,
      barangId: (map['barangId'] as String?) ?? '',
      barangNama: (map['barangNama'] as String?) ?? '',
      peminjamNama: (map['peminjamNama'] as String?) ?? '',
      peminjamNim: (map['peminjamNim'] as String?) ?? '',
      organisasi: (map['organisasi'] as String?) ?? '',
      keperluan: (map['keperluan'] as String?) ?? '',
      tanggalPinjam:
          DateHelper.tryParseIsoDate(map['tanggalPinjam'] as String?) ??
          cadangan,
      tanggalKembali:
          DateHelper.tryParseIsoDate(map['tanggalKembali'] as String?) ??
          cadangan,
      status: statusPeminjamanFromDb((map['status'] as String?) ?? ''),
      catatan: (map['catatan'] as String?) ?? '',
      alasanPenolakan: map['alasanPenolakan'] as String?,
      createdAt: DateTime.parse(
        (map['createdAt'] as String?) ?? '1970-01-01T00:00:00.000',
      ),
      updatedAt: DateTime.parse(
        (map['updatedAt'] as String?) ?? '1970-01-01T00:00:00.000',
      ),
      isSynced: _bacaBoolean(map['isSynced']),
      isDeleted: _bacaBoolean(map['isDeleted']),
      sudahDiServer: _bacaBoolean(map['sudahDiServer']),
    );
  }

  /// Membaca satu baris JSON dari REST API.
  factory Peminjaman.fromApiJson(Map<String, Object?> json) {
    final String? id = json['id'] as String?;
    if (id == null || id.isEmpty) {
      throw const AppFailure('Data peminjaman dari server tidak memiliki id.');
    }
    final DateTime cadangan = DateTime.fromMillisecondsSinceEpoch(0);
    final DateTime createdAt = _waktuLokalDariApi(json['createdAt'], cadangan);
    return Peminjaman(
      id: id,
      barangId: (json['barangId'] as String?) ?? '',
      barangNama: (json['barangNama'] as String?) ?? '',
      peminjamNama: (json['peminjamNama'] as String?) ?? '',
      peminjamNim: (json['peminjamNim'] as String?) ?? '',
      organisasi: (json['organisasi'] as String?) ?? '',
      keperluan: (json['keperluan'] as String?) ?? '',
      tanggalPinjam:
          DateHelper.tryParseIsoDate(json['tanggalPinjam'] as String?) ??
          cadangan,
      tanggalKembali:
          DateHelper.tryParseIsoDate(json['tanggalKembali'] as String?) ??
          cadangan,
      status: statusPeminjamanFromDb((json['status'] as String?) ?? ''),
      catatan: (json['catatan'] as String?) ?? '',
      alasanPenolakan: json['alasanPenolakan'] as String?,
      createdAt: createdAt,
      updatedAt: _waktuLokalDariApi(json['updatedAt'], createdAt),
      isSynced: true,
      isDeleted: _bacaBoolean(json['isDeleted']),
      sudahDiServer: true,
    );
  }
}
