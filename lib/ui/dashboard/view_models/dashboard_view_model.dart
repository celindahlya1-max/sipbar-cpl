import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/peminjaman.dart';
import '../../../domain/models/statistik_inventaris.dart';
import '../../auth/view_models/session_controller.dart';

/// Data lengkap dashboard: statistik + antrean yang perlu diverifikasi.
class DashboardData {
  const DashboardData({required this.statistik, required this.antrean});

  final StatistikInventaris statistik;
  final List<Peminjaman> antrean;
}

/// Ringkasan inventaris untuk dashboard pengelola.
class DashboardViewModel extends AsyncNotifier<DashboardData> {
  @override
  Future<DashboardData> build() {
    ref.watch(sessionProvider);
    return _ambil();
  }

  Future<DashboardData> _ambil() async {
    final repo = ref.read(repositoryProvider);
    final StatistikInventaris statistik = await repo.statistikInventaris();
    final List<Peminjaman> semua = await repo.getDaftarPeminjaman();
    return DashboardData(
      statistik: statistik,
      antrean: semua
          .where((Peminjaman item) => item.status == StatusPeminjaman.menunggu)
          .take(5)
          .toList(growable: false),
    );
  }

  Future<void> muatUlang() async {
    try {
      final DashboardData data = await _ambil();
      state = AsyncData<DashboardData>(data);
    } catch (error, jejak) {
      state = AsyncError<DashboardData>(error, jejak);
    }
  }
}

final AsyncNotifierProvider<DashboardViewModel, DashboardData>
dashboardViewModelProvider =
    AsyncNotifierProvider<DashboardViewModel, DashboardData>(
      DashboardViewModel.new,
    );
