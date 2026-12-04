import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/app_failure.dart';
import '../../../core/utils/date_helper.dart';
import '../../../data/providers.dart';
import '../../../domain/models/barang.dart';
import '../../../domain/models/peminjaman.dart';
import '../../../domain/models/session.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../auth/view_models/session_controller.dart';
import '../../barang/view_models/beranda_view_model.dart';
import '../../barang/view_models/detail_barang_view_model.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/sync_status.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../view_models/peminjaman_detail_view_model.dart';
import '../view_models/peminjaman_list_view_model.dart';

/// Form pengajuan baru atau perubahan jadwal peminjaman.
class PeminjamanFormScreen extends ConsumerStatefulWidget {
  const PeminjamanFormScreen({this.barangId, this.peminjamanId, super.key})
    : assert(barangId != null || peminjamanId != null);

  /// Wajib untuk pengajuan baru.
  final String? barangId;

  /// Diisi saat mengubah jadwal pengajuan yang sudah ada.
  final String? peminjamanId;

  @override
  ConsumerState<PeminjamanFormScreen> createState() =>
      _PeminjamanFormScreenState();
}

class _PeminjamanFormScreenState extends ConsumerState<PeminjamanFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _keperluan = TextEditingController();
  final TextEditingController _catatan = TextEditingController();

  Barang? _barang;
  Peminjaman? _awal;
  DateTime _mulai = DateHelper.today();
  DateTime _selesai = DateHelper.today();
  bool _memuat = true;
  bool _menyimpan = false;
  String? _galatMuat;
  String? _galatSimpan;

  bool get _modeUbah => widget.peminjamanId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muatData());
  }

  @override
  void dispose() {
    _keperluan.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    try {
      final Session? sesi = ref.read(sessionProvider).value;
      if (sesi == null) {
        setState(() {
          _memuat = false;
          _galatMuat = 'Sesi pengguna tidak ditemukan. Silakan masuk ulang.';
        });
        return;
      }

      Peminjaman? awal;
      if (_modeUbah) {
        awal = await ref
            .read(repositoryProvider)
            .getPeminjamanById(widget.peminjamanId!);
        if (awal == null || awal.isDeleted) {
          setState(() {
            _memuat = false;
            _galatMuat = 'Pengajuan tidak ditemukan atau sudah dihapus.';
          });
          return;
        }
        if (!sesi.peran.adalahPengelola && awal.peminjamNim != sesi.nim) {
          setState(() {
            _memuat = false;
            _galatMuat = 'Anda tidak memiliki akses ke pengajuan ini.';
          });
          return;
        }
        if (!awal.dapatDiubahJadwal) {
          setState(() {
            _memuat = false;
            _galatMuat =
                'Jadwal tidak dapat diubah saat status ${awal!.status.label}.';
          });
          return;
        }
      }

      final String barangId = awal?.barangId ?? widget.barangId!;
      final Barang? barang = await ref
          .read(repositoryProvider)
          .getBarangById(barangId);
      if (barang == null || barang.isDeleted) {
        setState(() {
          _memuat = false;
          _galatMuat = 'Barang tidak ditemukan atau sudah dihapus.';
        });
        return;
      }

      _keperluan.text = awal?.keperluan ?? '';
      _catatan.text = awal?.catatan ?? '';
      final DateTime hariIni = DateHelper.today();
      final DateTime mulai = awal != null
          ? DateHelper.dateOnly(awal.tanggalPinjam)
          : hariIni;
      final DateTime selesai = awal != null
          ? DateHelper.dateOnly(awal.tanggalKembali)
          : hariIni;
      setState(() {
        _awal = awal;
        _barang = barang;
        _mulai = mulai.isBefore(hariIni) ? hariIni : mulai;
        _selesai = selesai.isBefore(_mulai) ? _mulai : selesai;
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
            : 'Gagal membaca data dari perangkat.';
      });
    }
  }

  Future<void> _pilihTanggal({required bool mulai}) async {
    final DateTime hariIni = DateHelper.today();
    final DateTime nilaiAwal = mulai ? _mulai : _selesai;
    final DateTime initial = nilaiAwal.isBefore(hariIni) ? hariIni : nilaiAwal;
    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: hariIni,
      lastDate: hariIni.add(const Duration(days: 365)),
      helpText: mulai ? 'Pilih tanggal pinjam' : 'Pilih tanggal kembali',
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      if (mulai) {
        _mulai = DateHelper.dateOnly(hasil);
        if (_selesai.isBefore(_mulai)) {
          _selesai = _mulai;
        }
      } else {
        _selesai = DateHelper.dateOnly(hasil);
      }
      _galatSimpan = null;
    });
  }

  Future<void> _simpan() async {
    if (_menyimpan || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final Barang? barang = _barang;
    final Session? sesi = ref.read(sessionProvider).value;
    if (barang == null || sesi == null) {
      setState(() => _galatSimpan = 'Data barang atau sesi tidak tersedia.');
      return;
    }
    if (_selesai.isBefore(_mulai)) {
      setState(
        () => _galatSimpan =
            'Tanggal kembali tidak boleh sebelum tanggal pinjam.',
      );
      return;
    }
    if (_mulai.isBefore(DateHelper.today())) {
      setState(() => _galatSimpan = 'Tanggal pinjam tidak boleh di masa lalu.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _menyimpan = true;
      _galatSimpan = null;
    });

    try {
      final bool bentrok = await ref
          .read(repositoryProvider)
          .cekBentrok(
            barangId: barang.id,
            tanggalPinjam: _mulai,
            tanggalKembali: _selesai,
            kecualiId: _awal?.id,
          );
      if (!mounted) {
        return;
      }
      if (bentrok) {
        setState(() {
          _menyimpan = false;
          _galatSimpan =
              'Jadwal bertabrakan dengan peminjaman yang sudah disetujui. '
              'Pilih tanggal lain.';
        });
        return;
      }

      final DateTime sekarang = DateTime.now();
      final Peminjaman data =
          _awal?.copyWith(
            tanggalPinjam: _mulai,
            tanggalKembali: _selesai,
            keperluan: _keperluan.text.trim(),
            catatan: _catatan.text.trim(),
            status: _awal?.status == StatusPeminjaman.bentrok
                ? StatusPeminjaman.menunggu
                : _awal?.status,
            bersihkanAlasan: _awal?.status == StatusPeminjaman.bentrok,
            updatedAt: sekarang,
            isSynced: false,
          ) ??
          Peminjaman(
            id: const Uuid().v4(),
            barangId: barang.id,
            barangNama: barang.nama,
            peminjamNama: sesi.nama,
            peminjamNim: sesi.nim,
            organisasi: sesi.organisasi,
            keperluan: _keperluan.text.trim(),
            tanggalPinjam: _mulai,
            tanggalKembali: _selesai,
            status: StatusPeminjaman.menunggu,
            catatan: _catatan.text.trim(),
            createdAt: sekarang,
            updatedAt: sekarang,
            isSynced: false,
            isDeleted: false,
            sudahDiServer: false,
          );

      await ref.read(repositoryProvider).simpanPeminjaman(data);
      if (!mounted) {
        return;
      }
      _invalidasi(barang.id);
      final SyncOutcome? hasil = await sinkronSetelahPerubahan(context, ref);
      if (!mounted) {
        return;
      }
      _invalidasi(barang.id);
      tampilkanHasilSinkron(context, hasil);
      context.pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _menyimpan = false;
        _galatSimpan = error is AppFailure
            ? error.message
            : 'Pengajuan gagal disimpan. Silakan coba lagi.';
      });
      tampilkanError(context, error);
    }
  }

  void _invalidasi(String barangId) {
    ref.invalidate(peminjamanListProvider);
    final String? id = widget.peminjamanId;
    if (id != null) {
      ref.invalidate(peminjamanDetailProvider(id));
    }
    ref.invalidate(dashboardViewModelProvider);
    ref.invalidate(berandaViewModelProvider);
    ref.invalidate(barangDetailProvider(barangId));
    ref.invalidate(jadwalBarangProvider(barangId));
  }

  @override
  Widget build(BuildContext context) {
    final Barang? barang = _barang;
    final bool siap = !_memuat && _galatMuat == null && barang != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_modeUbah ? 'Ubah Jadwal' : 'Ajukan Peminjaman'),
      ),
      bottomNavigationBar: !siap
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
                  onPressed: _menyimpan ? null : _simpan,
                  icon: _menyimpan
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary,
                          ),
                        )
                      : Icon(
                          _modeUbah ? Icons.save_outlined : Icons.send_outlined,
                        ),
                  label: Text(
                    _menyimpan
                        ? 'Menyimpan...'
                        : _modeUbah
                        ? 'Simpan Perubahan'
                        : 'Kirim Pengajuan',
                  ),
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
              judul: 'Tidak dapat melanjutkan',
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
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                children: <Widget>[
                  _KartuBarangForm(barang: barang!),
                  if (barang.status == StatusBarang.dipinjam) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    _PesanKecil(
                      ikon: Icons.info_outline,
                      warna: AppColors.warning,
                      pesan:
                          'Barang sedang dipinjam. Pengajuan tetap dapat '
                          'dikirim untuk jadwal setelah barang kembali.',
                    ),
                  ],
                  if (_galatSimpan != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    _PesanKecil(
                      ikon: Icons.error_outline,
                      warna: AppColors.danger,
                      pesan: _galatSimpan!,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Jadwal peminjaman',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _PemilihTanggal(
                          label: 'Tanggal pinjam',
                          tanggal: _mulai,
                          onTap: () => _pilihTanggal(mulai: true),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _PemilihTanggal(
                          label: 'Tanggal kembali',
                          tanggal: _selesai,
                          onTap: () => _pilihTanggal(mulai: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Durasi: '
                    '${_selesai.difference(_mulai).inDays + 1} hari',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TextFormField(
                    controller: _keperluan,
                    maxLines: 3,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Keperluan',
                      hintText: 'Contoh: Rapat kerja HIMA di aula kampus.',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                    validator: (String? nilai) {
                      final String isi = (nilai ?? '').trim();
                      if (isi.isEmpty) {
                        return 'Keperluan wajib diisi.';
                      }
                      if (isi.length < 5) {
                        return 'Keperluan minimal 5 karakter.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _catatan,
                    maxLines: 2,
                    maxLength: 255,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Catatan tambahan (opsional)',
                      hintText: 'Kebutuhan khusus atau info tambahan.',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.sticky_note_2_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _PesanKecil(
                    ikon: Icons.cloud_upload_outlined,
                    warna: AppColors.primary,
                    pesan:
                        'Pengajuan disimpan lokal lebih dulu dan dikirim '
                        'saat server terhubung. Konflik jadwal diperiksa '
                        'di perangkat dan server.',
                  ),
                ],
              ),
            ),
    );
  }
}

class _KartuBarangForm extends StatelessWidget {
  const _KartuBarangForm({required this.barang});

  final Barang barang;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    barang.nama,
                    style: teks.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${barang.kategori.label} • ${barang.organisasi}',
                    style: teks.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            StatusBadge.barang(barang.status),
          ],
        ),
      ),
    );
  }
}

class _PemilihTanggal extends StatelessWidget {
  const _PemilihTanggal({
    required this.label,
    required this.tanggal,
    required this.onTap,
  });

  final String label;
  final DateTime tanggal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label, ${DateHelper.formatTanggal(tanggal)}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusField),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.event_outlined),
          ),
          child: Text(
            DateHelper.formatTanggal(tanggal),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _PesanKecil extends StatelessWidget {
  const _PesanKecil({
    required this.ikon,
    required this.warna,
    required this.pesan,
  });

  final IconData ikon;
  final Color warna;
  final String pesan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: warna.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(ikon, size: 20, color: warna),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              pesan,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textPrimary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
