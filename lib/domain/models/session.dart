import 'dart:convert';

/// Peran pengguna pada SIPBAR CPL.
enum PeranPengguna { peminjam, pengelola }

extension PeranPenggunaLabel on PeranPengguna {
  String get label => switch (this) {
    PeranPengguna.peminjam => 'Peminjam',
    PeranPengguna.pengelola => 'Pengelola Inventaris',
  };

  bool get adalahPengelola => this == PeranPengguna.pengelola;
}

PeranPengguna peranFromDb(String value) => PeranPengguna.values.firstWhere(
  (PeranPengguna e) => e.name == value,
  orElse: () => PeranPengguna.peminjam,
);

/// Sesi pengguna yang sedang login.
///
/// Disimpan sebagai JSON di tabel `meta` (mode lokal) sehingga aplikasi tetap
/// tahu siapa penggunanya walau dibuka ulang tanpa internet.
class Session {
  const Session({
    required this.userId,
    required this.nama,
    required this.nim,
    required this.organisasi,
    required this.peran,
    required this.loginAt,
  });

  final String userId;
  final String nama;
  final String nim;
  final String organisasi;
  final PeranPengguna peran;
  final DateTime loginAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'userId': userId,
      'nama': nama,
      'nim': nim,
      'organisasi': organisasi,
      'peran': peran.name,
      'loginAt': loginAt.toIso8601String(),
    };
  }

  factory Session.fromMap(Map<String, Object?> map) {
    return Session(
      userId: (map['userId'] as String?) ?? '',
      nama: (map['nama'] as String?) ?? '',
      nim: (map['nim'] as String?) ?? '',
      organisasi: (map['organisasi'] as String?) ?? '',
      peran: peranFromDb((map['peran'] as String?) ?? ''),
      loginAt:
          DateTime.tryParse((map['loginAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory Session.fromJson(String source) {
    final Map<String, Object?> data = Map<String, Object?>.from(
      jsonDecode(source) as Map,
    );
    return Session.fromMap(data);
  }
}
