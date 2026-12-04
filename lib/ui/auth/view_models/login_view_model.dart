import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_failure.dart';
import '../../../data/providers.dart';
import '../../../domain/models/session.dart';
import 'session_controller.dart';

/// Logika proses login.
///
/// Status [AsyncValue] dipakai layar login untuk menampilkan indikator loading
/// dan pesan error; tidak ada state data bersama yang disimpan via setState.
class LoginViewModel extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Mengembalikan true bila login berhasil.
  Future<bool> masuk({
    required String identifier,
    required String password,
  }) async {
    state = const AsyncLoading<void>();
    try {
      final Session sesi = await ref
          .read(repositoryProvider)
          .login(identifier: identifier, password: password);
      ref.read(sessionProvider.notifier).tandaiMasuk(sesi);
      state = const AsyncData<void>(null);
      return true;
    } on AppFailure catch (gagal, jejak) {
      state = AsyncError<void>(gagal, jejak);
      return false;
    } catch (error, jejak) {
      state = AsyncError<void>(AppFailure('Gagal masuk: $error'), jejak);
      return false;
    }
  }
}

final AsyncNotifierProvider<LoginViewModel, void> loginViewModelProvider =
    AsyncNotifierProvider<LoginViewModel, void>(LoginViewModel.new);
