/// Kegagalan yang pesannya aman dan sudah berbahasa Indonesia untuk pengguna.
///
/// Dipakai agar lapisan UI tidak perlu menebak isi pesan error dari exception
/// teknis (misalnya kesalahan Hive atau REST API).
class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
