import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/app_failure.dart';
import '../../../data/providers.dart';
import '../../../domain/models/barang.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/sync_status.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../view_models/beranda_view_model.dart';
import '../view_models/detail_barang_view_model.dart';

/// Form tambah/ubah barang untuk pengelola.
///
/// Status barang tidak diedit langsung: status berubah mengikuti alur
/// penyerahan dan pengembalian peminjaman agar konsisten.
class BarangFormScreen extends ConsumerStatefulWidget {
  const BarangFormScreen({this.barangId, super.key});

  /// null = tambah baru.
  final String? barangId;

  @override
  ConsumerState<BarangFormScreen> createState() => _BarangFormScreenState();
}

class _BarangFormScreenState extends ConsumerState<BarangFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _organisasi = TextEditingController();
  final TextEditingController _deskripsi = TextEditingController();

  KategoriBarang _kategori = KategoriBarang.perlengkapan;
  KondisiBarang _kondisi = KondisiBarang.baik;
  Barang? _awal;
  bool _memuat = false;
  bool _sedangSimpan = false;
  String? _galatMuat;

  bool get _modeUbah => widget.barangId != null;

  @override
  void initState() {
    super.initState();
    if (_modeUbah) {
      _memuat = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _muatData());
    }
  }

  @override
  void dispose() {
    _nama.dispose();
    _organisasi.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    try {
      final Barang? barang = await ref
          .read(repositoryProvider)
          .getBarangById(widget.barangId!);
      if (!mounted) {
        return;
      }
      if (barang == null || barang.isDeleted) {
        setState(() {
          _memuat = false;
          _galatMuat = 'Barang tidak ditemukan atau sudah dihapus.';
        });
        return;
      }
      _nama.text = barang.nama;
      _organisasi.text = barang.organisasi;
      _deskripsi.text = barang.deskripsi;
      setState(() {
        _awal = barang;
        _kategori = barang.kategori;
        _kondisi = barang.kondisi;
        _memuat = false;
        _galatMuat = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _memuat = false;
        _galatMuat = error is AppFailure
            ? error.message
            : 'Gagal membaca data barang dari perangkat.';
      });
    }
  }

  Future<void> _simpan() async {
    if (_sedangSimpan || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _sedangSimpan = true);

    final DateTime sekarang = DateTime.now();
    final Barang barang = Barang(
      id: _awal?.id ?? const Uuid().v4(),
      nama: _nama.text.trim(),
      kategori: _kategori,
      organisasi: _organisasi.text.trim(),
      kondisi: _kondisi,
      deskripsi: _deskripsi.text.trim(),
      status: _awal?.status ?? StatusBarang.tersedia,
      createdAt: _awal?.createdAt ?? sekarang,
      updatedAt: sekarang,
      isSynced: false,
      isDeleted: false,
    );

    try {
      await ref.read(repositoryProvider).simpanBarang(barang);
      if (!mounted) {
        return;
      }
      ref.invalidate(berandaViewModelProvider);
      ref.invalidate(dashboardViewModelProvider);
      ref.invalidate(barangDetailProvider(barang.id));
      final SyncOutcome? hasil = await sinkronSetelahPerubahan(context, ref);
      if (!mounted) {
        return;
      }
      tampilkanHasilSinkron(context, hasil);
      context.pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _sedangSimpan = false);
      tampilkanError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_modeUbah ? 'Ubah Barang' : 'Tambah Barang')),
      bottomNavigationBar: _memuat || _galatMuat != null
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: FilledButton.icon(
                  onPressed: _sedangSimpan ? null : _simpan,
                  icon: _sedangSimpan
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_sedangSimpan ? 'Menyimpan...' : 'Simpan'),
                ),
              ),
            ),
      body: _memuat
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _galatMuat != null
          ? EmptyState(
              icon: Icons.error_outline,
              judul: 'Data tidak tersedia',
              pesan: _galatMuat!,
              aksi: FilledButton(
                onPressed: () {
                  setState(() {
                    _memuat = true;
                    _galatMuat = null;
                  });
                  _muatData();
                },
                child: const Text('Coba lagi'),
              ),
            )
          : _FormBarang(
              formKey: _formKey,
              nama: _nama,
              organisasi: _organisasi,
              deskripsi: _deskripsi,
              kategori: _kategori,
              kondisi: _kondisi,
              status: _awal?.status ?? StatusBarang.tersedia,
              modeUbah: _modeUbah,
              onKategori: (KategoriBarang? nilai) {
                if (nilai != null) {
                  setState(() => _kategori = nilai);
                }
              },
              onKondisi: (KondisiBarang? nilai) {
                if (nilai != null) {
                  setState(() => _kondisi = nilai);
                }
              },
            ),
    );
  }
}

class _FormBarang extends StatelessWidget {
  const _FormBarang({
    required this.formKey,
    required this.nama,
    required this.organisasi,
    required this.deskripsi,
    required this.kategori,
    required this.kondisi,
    required this.status,
    required this.modeUbah,
    required this.onKategori,
    required this.onKondisi,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nama;
  final TextEditingController organisasi;
  final TextEditingController deskripsi;
  final KategoriBarang kategori;
  final KondisiBarang kondisi;
  final StatusBarang status;
  final bool modeUbah;
  final ValueChanged<KategoriBarang?> onKategori;
  final ValueChanged<KondisiBarang?> onKondisi;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.cloud_upload_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Perubahan disimpan di perangkat lebih dulu, lalu dikirim '
                    'otomatis saat server terhubung.',
                    style: teks.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextFormField(
            controller: nama,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.sentences,
            autofocus: !modeUbah,
            decoration: const InputDecoration(
              labelText: 'Nama barang atau ruangan',
              hintText: 'Contoh: Proyektor Epson EB-X06',
              prefixIcon: Icon(Icons.inventory_2_outlined),
            ),
            validator: (String? nilai) {
              final String isi = (nilai ?? '').trim();
              if (isi.isEmpty) {
                return 'Nama barang wajib diisi.';
              }
              if (isi.length < 3) {
                return 'Nama barang minimal 3 karakter.';
              }
              if (isi.length > 100) {
                return 'Nama barang maksimal 100 karakter.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: organisasi,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Organisasi pemilik',
              hintText: 'Contoh: HIMA Teknologi Informasi',
              prefixIcon: Icon(Icons.groups_outlined),
            ),
            validator: (String? nilai) {
              final String isi = (nilai ?? '').trim();
              if (isi.isEmpty) {
                return 'Organisasi wajib diisi.';
              }
              if (isi.length > 100) {
                return 'Organisasi maksimal 100 karakter.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<KategoriBarang>(
            initialValue: kategori,
            decoration: const InputDecoration(
              labelText: 'Kategori',
              prefixIcon: Icon(Icons.category_outlined),
            ),
            items: <DropdownMenuItem<KategoriBarang>>[
              for (final KategoriBarang item in KategoriBarang.values)
                DropdownMenuItem<KategoriBarang>(
                  value: item,
                  child: Text(item.label),
                ),
            ],
            onChanged: onKategori,
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<KondisiBarang>(
            initialValue: kondisi,
            decoration: const InputDecoration(
              labelText: 'Kondisi',
              prefixIcon: Icon(Icons.build_outlined),
            ),
            items: <DropdownMenuItem<KondisiBarang>>[
              for (final KondisiBarang item in KondisiBarang.values)
                DropdownMenuItem<KondisiBarang>(
                  value: item,
                  child: Text(item.label),
                ),
            ],
            onChanged: onKondisi,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: deskripsi,
            maxLines: 5,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Deskripsi (opsional)',
              hintText: 'Spesifikasi, lokasi penyimpanan, atau catatan lain.',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes_outlined),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Status ketersediaan'),
                      SizedBox(height: 2),
                      Text(
                        'Berubah otomatis mengikuti peminjaman.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge.barang(status),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
