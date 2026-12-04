import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Hash kata sandi untuk mode lokal (aplikasi berjalan tanpa auth server).
///
/// Catatan: SHA-256 + salt memadai untuk proyek kuliah/demo. Untuk produksi,
/// gunakan algoritma khusus kata sandi (bcrypt/argon2) di sisi backend.
class PasswordHasher {
  const PasswordHasher._();

  static String hash(String rawPassword, {required String salt}) {
    final String gabungan = '$salt::$rawPassword';
    return sha256.convert(utf8.encode(gabungan)).toString();
  }

  static bool verify(
    String rawPassword, {
    required String salt,
    required String expectedHash,
  }) {
    return hash(rawPassword, salt: salt) == expectedHash;
  }
}
