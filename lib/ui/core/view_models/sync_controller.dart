import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_failure.dart';
import '../../../data/providers.dart';
import '../../../domain/models/sync_outcome.dart';

/// Status sinkronisasi yang ditampilkan di banner, profil, dan dashboard.
class SyncUiState {
  const SyncUiState({
    this.sedang = false,
    this.offline = true,
    this.pending = 0,
    this.terakhirSinkron,
    this.hasil,
    this.pesan,
  });

  final bool sedang;
  final bool offline;
  final int pending;
  final DateTime? terakhirSinkron;
  final SyncOutcome? hasil;
  final String? pesan;

  bool get adaPending => pending > 0;

  SyncUiState copyWith({
    bool? sedang,
    bool? offline,
    int? pending,
    DateTime? terakhirSinkron,
    SyncOutcome? hasil,
    String? pesan,
    bool bersihkanPesan = false,
  }) {
    return SyncUiState(
      sedang: sedang ?? this.sedang,
      offline: offline ?? this.offline,
      pending: pending ?? this.pending,
      terakhirSinkron: terakhirSinkron ?? this.terakhirSinkron,
      hasil: hasil ?? this.hasil,
      pesan: bersihkanPesan ? null : (pesan ?? this.pesan),
    );
  }
}

/// Satu pintu untuk memicu sinkronisasi, mencegah dua request berjalan
/// bersamaan saat tombol ditekan berulang atau beberapa layar memuat.
class SyncController extends AsyncNotifier<SyncUiState> {
  Future<SyncOutcome?>? _aktif;

  @override
  Future<SyncUiState> build() async {
    final repo = ref.watch(repositoryProvider);
    return SyncUiState(
      offline: repo.modeLokal,
      pending: await repo.jumlahBelumSinkron(),
      terakhirSinkron: await repo.ambilLastSync(),
    );
  }

  Future<SyncOutcome?> sinkronkan() {
    final Future<SyncOutcome?>? aktif = _aktif;
    if (aktif != null) {
      return aktif;
    }
    final Future<SyncOutcome?> baru = _jalankan();
    _aktif = baru;
    return baru.whenComplete(() => _aktif = null);
  }

  Future<SyncOutcome?> _jalankan() async {
    final repo = ref.read(repositoryProvider);
    final SyncUiState sebelum = state.value ?? const SyncUiState(sedang: false);
    state = AsyncData<SyncUiState>(sebelum.copyWith(sedang: true));
    try {
      final SyncOutcome hasil = await repo.sinkronkan();
      final SyncUiState sesudah = SyncUiState(
        sedang: false,
        offline: hasil.offline,
        pending: await repo.jumlahBelumSinkron(),
        terakhirSinkron: hasil.waktuServer ?? sebelum.terakhirSinkron,
        hasil: hasil,
        pesan: hasil.adaKegagalan ? hasil.gagal.first : null,
      );
      state = AsyncData<SyncUiState>(sesudah);
      return hasil;
    } on AppFailure catch (gagal, jejak) {
      state = AsyncData<SyncUiState>(
        sebelum.copyWith(
          sedang: false,
          offline: true,
          pending: await repo.jumlahBelumSinkron(),
          pesan: gagal.message,
        ),
      );
      state = AsyncError<SyncUiState>(gagal, jejak);
      return null;
    } catch (error, jejak) {
      state = AsyncError<SyncUiState>(error, jejak);
      return null;
    }
  }

  /// Menyegarkan jumlah pending setelah simpan/hapus lokal tanpa jaringan.
  Future<void> segarkanStatusLokal() async {
    final repo = ref.read(repositoryProvider);
    final SyncUiState lama = state.value ?? const SyncUiState();
    state = AsyncData<SyncUiState>(
      lama.copyWith(
        pending: await repo.jumlahBelumSinkron(),
        terakhirSinkron: await repo.ambilLastSync(),
      ),
    );
  }
}

final AsyncNotifierProvider<SyncController, SyncUiState> syncProvider =
    AsyncNotifierProvider<SyncController, SyncUiState>(SyncController.new);
