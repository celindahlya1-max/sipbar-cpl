import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/barang.dart';
import '../../auth/view_models/session_controller.dart';

/// Daftar barang untuk beranda dan halaman kelola barang.
///
/// Data selalu dibaca dari Hive. Pencarian/filter dilakukan di service lokal
/// agar tetap instan walaupun perangkat offline.
class BerandaViewModel extends AsyncNotifier<List<Barang>> {
  String _keyword = '';
  KategoriBarang? _kategori;

  String get keyword => _keyword;
  KategoriBarang? get kategori => _kategori;

  @override
  Future<List<Barang>> build() {
    // Ikut membangun ulang saat pengguna berganti (login/logout).
    ref.watch(sessionProvider);
    return _ambil();
  }

  Future<List<Barang>> _ambil() {
    return ref
        .read(repositoryProvider)
        .getDaftarBarang(keyword: _keyword, kategori: _kategori);
  }

  Future<void> terapkanFilter({
    String? keyword,
    KategoriBarang? kategori,
    bool bersihkanKategori = false,
  }) async {
    _keyword = keyword ?? _keyword;
    _kategori = bersihkanKategori ? null : (kategori ?? _kategori);
    try {
      final List<Barang> data = await _ambil();
      state = AsyncData<List<Barang>>(data);
    } catch (error, jejak) {
      state = AsyncError<List<Barang>>(error, jejak);
    }
  }

  /// Muat ulang tanpa mengosongkan daftar yang sedang tampil.
  Future<void> muatUlang() async {
    await terapkanFilter();
  }

  /// Dipakai tombol "Coba lagi" saat state error.
  Future<void> muatUlangDenganLoading() async {
    state = const AsyncLoading<List<Barang>>();
    state = await AsyncValue.guard<List<Barang>>(_ambil);
  }
}

final AsyncNotifierProvider<BerandaViewModel, List<Barang>>
berandaViewModelProvider =
    AsyncNotifierProvider<BerandaViewModel, List<Barang>>(BerandaViewModel.new);
