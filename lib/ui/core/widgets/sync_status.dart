import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_failure.dart';
import '../../../core/utils/date_helper.dart';
import '../../../domain/models/sync_outcome.dart';
import '../themes/app_colors.dart';
import '../themes/app_spacing.dart';
import '../view_models/sync_controller.dart';

/// Kartu status sinkronisasi. Dipakai di beranda, dashboard, dan profil.
class SyncStatusCard extends ConsumerWidget {
  const SyncStatusCard({this.ringkas = false, super.key});

  final bool ringkas;

  Future<void> _sinkron(BuildContext context, WidgetRef ref) async {
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    if (!context.mounted) {
      return;
    }
    if (hasil == null) {
      final SyncUiState? status = ref.read(syncProvider).value;
      _snack(
        context,
        status?.pesan ?? 'Sinkronisasi gagal. Data lokal tetap aman.',
        AppColors.danger,
      );
      return;
    }
    _snack(
      context,
      hasil.ringkasan,
      hasil.offline || hasil.adaKonflik ? AppColors.warning : AppColors.success,
    );
  }

  void _snack(BuildContext context, String pesan, Color warna) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(pesan), backgroundColor: warna));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SyncUiState> asyncStatus = ref.watch(syncProvider);
    final SyncUiState status = asyncStatus.value ?? const SyncUiState();
    final TextTheme teks = Theme.of(context).textTheme;
    final bool offline = status.offline;
    final Color warna = offline
        ? AppColors.warning
        : status.pending > 0
        ? AppColors.primary
        : AppColors.success;
    final String judul = status.sedang
        ? 'Menyinkronkan...'
        : offline
        ? 'Mode offline'
        : status.pending > 0
        ? '${status.pending} perubahan menunggu'
        : 'Semua data tersinkron';
    final String keterangan = offline
        ? 'Data tetap bisa dipakai. Perubahan akan dikirim saat server terhubung.'
        : status.terakhirSinkron == null
        ? 'Tekan sinkron untuk mengambil data terbaru dari server.'
        : 'Terakhir sinkron ${DateHelper.formatWaktu(status.terakhirSinkron!)}';

    if (ringkas) {
      return Semantics(
        liveRegion: true,
        button: !status.sedang,
        label: '$judul. $keterangan',
        onTap: status.sedang ? null : () => _sinkron(context, ref),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: status.sedang ? null : () => _sinkron(context, ref),
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                border: Border.all(color: warna.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (status.sedang)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: warna,
                      ),
                    )
                  else
                    Icon(
                      offline
                          ? Icons.cloud_off_outlined
                          : status.pending > 0
                          ? Icons.cloud_upload_outlined
                          : Icons.cloud_done_outlined,
                      size: 16,
                      color: warna,
                    ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    status.sedang
                        ? 'Sinkron...'
                        : offline
                        ? 'Offline'
                        : status.pending > 0
                        ? '${status.pending} pending'
                        : 'Sinkron',
                    style: teks.labelSmall?.copyWith(
                      color: warna,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: warna.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    offline
                        ? Icons.cloud_off_outlined
                        : status.pending > 0
                        ? Icons.cloud_upload_outlined
                        : Icons.cloud_done_outlined,
                    color: warna,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        judul,
                        style: teks.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        keterangan,
                        style: teks.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton.filledTonal(
                  tooltip: 'Sinkronkan sekarang',
                  onPressed: status.sedang
                      ? null
                      : () => _sinkron(context, ref),
                  icon: status.sedang
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _InfoPill(
                  label: '${status.pending} pending',
                  ikon: Icons.outbox_outlined,
                ),
                if (status.hasil != null)
                  _InfoPill(
                    label:
                        '${status.hasil!.totalDitarik} ditarik / ${status.hasil!.totalTerkirim} dikirim',
                    ikon: Icons.swap_vert,
                  ),
                if (status.hasil?.adaKonflik ?? false)
                  _InfoPill(
                    label: '${status.hasil!.konflik.length} bentrok',
                    ikon: Icons.event_busy_outlined,
                    warna: AppColors.danger,
                  ),
              ],
            ),
            if (status.pesan != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                status.pesan!,
                style: teks.bodySmall?.copyWith(
                  color: AppColors.danger,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.label,
    required this.ikon,
    this.warna = AppColors.textSecondary,
  });

  final String label;
  final IconData ikon;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: warna),
          ),
        ],
      ),
    );
  }
}

/// Menyegarkan jumlah pending lalu mencoba sinkron setelah perubahan lokal.
Future<SyncOutcome?> sinkronSetelahPerubahan(
  BuildContext context,
  WidgetRef ref,
) async {
  await ref.read(syncProvider.notifier).segarkanStatusLokal();
  if (!context.mounted) {
    return null;
  }
  return ref.read(syncProvider.notifier).sinkronkan();
}

/// Menampilkan hasil sinkronisasi dengan pesan yang ramah.
void tampilkanHasilSinkron(BuildContext context, SyncOutcome? hasil) {
  if (!context.mounted) {
    return;
  }
  if (hasil == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tersimpan di perangkat. Sinkronisasi akan dicoba lagi.'),
        backgroundColor: AppColors.warning,
      ),
    );
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(hasil.ringkasan),
      backgroundColor: hasil.offline || hasil.adaKonflik
          ? AppColors.warning
          : AppColors.success,
    ),
  );
}

/// Menampilkan AppFailure atau error umum dalam SnackBar.
void tampilkanError(BuildContext context, Object error) {
  final String pesan = error is AppFailure
      ? error.message
      : 'Terjadi kesalahan. Silakan coba lagi.';
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(pesan), backgroundColor: AppColors.danger),
    );
}
