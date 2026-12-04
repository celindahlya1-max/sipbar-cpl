import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/session.dart';

/// Menyimpan sesi pengguna yang sedang login.
///
/// Sesi dipulihkan dari Hive setiap aplikasi dibuka sehingga pengguna tidak
/// perlu login ulang, dan router dapat menjaga hak akses berdasarkan peran.
class SessionController extends AsyncNotifier<Session?> {
  @override
  Future<Session?> build() => ref.watch(repositoryProvider).ambilSesi();

  /// Dipanggil setelah login berhasil (sesi sudah tersimpan di Hive).
  void tandaiMasuk(Session sesi) {
    state = AsyncData<Session?>(sesi);
  }

  /// Logout: hapus sesi di Hive lalu kosongkan state.
  Future<void> keluar() async {
    await ref.read(repositoryProvider).logout();
    state = const AsyncData<Session?>(null);
  }

  /// Dipakai halaman login bila butuh membaca ulang sesi dari database.
  Future<void> muatUlang() async {
    state = const AsyncLoading<Session?>();
    state = await AsyncValue.guard<Session?>(
      () => ref.read(repositoryProvider).ambilSesi(),
    );
  }
}

final AsyncNotifierProvider<SessionController, Session?> sessionProvider =
    AsyncNotifierProvider<SessionController, Session?>(SessionController.new);
