import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/peminjaman.dart';
import '../../../domain/models/session.dart';
import '../../auth/view_models/session_controller.dart';

enum FilterPeminjaman { semua, menunggu, disetujui, dipinjam, bentrok, selesai }

extension FilterPeminjamanLabel on FilterPeminjaman {
  String get label => switch (this) {
    FilterPeminjaman.semua => 'Semua',
    FilterPeminjaman.menunggu => 'Menunggu',
    FilterPeminjaman.disetujui => 'Disetujui',
    FilterPeminjaman.dipinjam => 'Dipinjam',
    FilterPeminjaman.bentrok => 'Bentrok',
    FilterPeminjaman.selesai => 'Selesai',
  };
}

/// Daftar peminjaman sesuai peran: peminjam melihat miliknya, pengelola
/// melihat seluruh pengajuan.
class PeminjamanListViewModel extends AsyncNotifier<List<Peminjaman>> {
  FilterPeminjaman _filter = FilterPeminjaman.semua;

  FilterPeminjaman get filter => _filter;

  @override
  Future<List<Peminjaman>> build() {
    ref.watch(sessionProvider);
    return _ambil();
  }

  Future<List<Peminjaman>> _ambil() async {
    final Session? sesi = ref.read(sessionProvider).value;
    if (sesi == null) {
      return const <Peminjaman>[];
    }
    final List<Peminjaman> semua = await ref
        .read(repositoryProvider)
        .getDaftarPeminjaman(
          peminjamNim: sesi.peran.adalahPengelola ? null : sesi.nim,
        );
    return semua.where(_lolosFilter).toList(growable: false);
  }

  bool _lolosFilter(Peminjaman item) {
    return switch (_filter) {
      FilterPeminjaman.semua => true,
      FilterPeminjaman.menunggu => item.status == StatusPeminjaman.menunggu,
      FilterPeminjaman.disetujui => item.status == StatusPeminjaman.disetujui,
      FilterPeminjaman.dipinjam => item.status == StatusPeminjaman.dipinjam,
      FilterPeminjaman.bentrok => item.status == StatusPeminjaman.bentrok,
      FilterPeminjaman.selesai =>
        item.status == StatusPeminjaman.dikembalikan ||
            item.status == StatusPeminjaman.ditolak ||
            item.status == StatusPeminjaman.dibatalkan,
    };
  }

  Future<void> terapkanFilter(FilterPeminjaman filter) async {
    _filter = filter;
    try {
      state = AsyncData<List<Peminjaman>>(await _ambil());
    } catch (error, jejak) {
      state = AsyncError<List<Peminjaman>>(error, jejak);
    }
  }

  Future<void> muatUlang() async {
    try {
      state = AsyncData<List<Peminjaman>>(await _ambil());
    } catch (error, jejak) {
      state = AsyncError<List<Peminjaman>>(error, jejak);
    }
  }
}

final AsyncNotifierProvider<PeminjamanListViewModel, List<Peminjaman>>
peminjamanListProvider =
    AsyncNotifierProvider<PeminjamanListViewModel, List<Peminjaman>>(
      PeminjamanListViewModel.new,
    );
