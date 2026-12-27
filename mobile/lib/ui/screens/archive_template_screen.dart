import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../sheets/date_range_sheet.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'daftar_detail_screen.dart';

/// Layar Arsip & Template Perjalanan:
/// Menyimpan daftar perjalanan lama yang bisa dipakai ulang ("Pakai lagi") jadi daftar baru.
class ArchiveTemplateScreen extends StatefulWidget {
  const ArchiveTemplateScreen({super.key});

  @override
  State<ArchiveTemplateScreen> createState() => _ArchiveTemplateScreenState();
}

class _ArchiveTemplateScreenState extends State<ArchiveTemplateScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await context.read<SessionController>().refreshArchive();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _useTemplate(DaftarBawaan template) async {
    final session = context.read<SessionController>();
    if (session.token == null) return;

    final judulCtrl = TextEditingController(text: template.judul);
    DateTime? berangkat;
    DateTime? pulang;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.blueLight,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Pakai template perjalanan', style: AppText.title),
                const SizedBox(height: 4),
                Text(
                  '${template.totalBarang} barang dari "${template.judul}" akan disalin ke daftar baru (centang & pembawa direset).',
                  style: AppText.caption,
                ),
                const SizedBox(height: 16),
                const Text('Nama perjalanan baru', style: AppText.label),
                const SizedBox(height: 6),
                TextField(
                  controller: judulCtrl,
                  decoration: const InputDecoration(hintText: 'Contoh: Trip Pantai #2'),
                ),
                const SizedBox(height: 14),
                const Text('Tanggal berangkat & pulang (opsional)', style: AppText.label),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () async {
                    final range = await showHotelDateRangeSheet(
                      ctx,
                      initialBerangkat: berangkat,
                      initialPulang: pulang,
                    );
                    if (range != null) {
                      setSheetState(() {
                        berangkat = range.berangkat;
                        pulang = range.pulang;
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blueLight),
                    ),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.calendar, size: 17, color: AppColors.navy),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppFormatters.rentangTanggal(berangkat, pulang) ??
                                'Pilih tanggal di kalender',
                            style: AppText.body,
                          ),
                        ),
                        const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Buat daftar dari template',
                  icon: LucideIcons.copyPlus,
                  onPressed: () {
                    if (judulCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx, true);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final created = await session.api.pakaiTemplate(
          session.token!,
          template.id,
          judul: judulCtrl.text.trim(),
          tanggalBerangkat: berangkat,
          tanggalPulang: pulang,
        );
        await session.refreshHome();
        if (!mounted) return;
        showSnack(context, 'Daftar "${created.judul}" dibuat dari template!');
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => DaftarDetailScreen(daftarId: created.id)),
        );
        if (mounted) _refresh();
      } catch (e) {
        if (mounted) showSnack(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _restoreToActive(DaftarBawaan daftar) async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    try {
      await session.api.setArsipDaftar(session.token!, daftar.id, diarsipkan: false);
      await Future.wait([session.refreshArchive(), session.refreshHome()]);
      if (mounted) showSnack(context, '"${daftar.judul}" dikembalikan ke daftar aktif.');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final archived = session.archivedList;

    return Scaffold(
      appBar: AppBar(title: const Text('Arsip & Template')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                children: [
                  // Kartu Tips Bako
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.blueLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      children: [
                        BakoMascot(size: 52, mood: BakoMood.smile),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Tips Bako: simpan daftar jadi template, besok tinggal pakai lagi tanpa ngetik ulang.',
                            style: AppText.body,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (archived.isEmpty) ...[
                    const SizedBox(height: 36),
                    const Center(child: BakoMascot(size: 100, mood: BakoMood.surprised)),
                    const SizedBox(height: 14),
                    const Text(
                      'Belum ada arsip perjalanan',
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Buka Detail daftar lalu pilih menu "Arsipkan jadi template" agar bisa dipakai lagi kapan saja.',
                      textAlign: TextAlign.center,
                      style: AppText.bodyMuted,
                    ),
                  ] else
                    for (final item in archived) ...[
                      _ArchiveCard(
                        daftar: item,
                        onUseTemplate: () => _useTemplate(item),
                        onRestore: () => _restoreToActive(item),
                        onOpenDetail: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DaftarDetailScreen(daftarId: item.id),
                            ),
                          );
                          if (mounted) _refresh();
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
    );
  }
}

class _ArchiveCard extends StatelessWidget {
  const _ArchiveCard({
    required this.daftar,
    required this.onUseTemplate,
    required this.onRestore,
    required this.onOpenDetail,
  });

  final DaftarBawaan daftar;
  final VoidCallback onUseTemplate;
  final VoidCallback onRestore;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final previewItems = daftar.barang.take(3).map((b) => b.nama).join(', ');
    final moreCount = daftar.barang.length > 3 ? ' +${daftar.barang.length - 3} lainnya' : '';

    return InkWell(
      onTap: onOpenDetail,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.blueLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.bluePale,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.layers, size: 20, color: AppColors.navy),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(daftar.judul, style: AppText.subtitle),
                      Text(
                        '${daftar.totalBarang} barang${AppFormatters.rentangTanggal(daftar.tanggalBerangkat, daftar.tanggalPulang) != null ? ' · ${AppFormatters.rentangTanggal(daftar.tanggalBerangkat, daftar.tanggalPulang)}' : ''}',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
                  onSelected: (v) {
                    if (v == 'restore') onRestore();
                    if (v == 'detail') onOpenDetail();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'detail', child: Text('Lihat isi barang')),
                    PopupMenuItem(value: 'restore', child: Text('Kembalikan ke daftar aktif')),
                  ],
                ),
              ],
            ),
            if (previewItems.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '$previewItems$moreCount',
                style: AppText.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onUseTemplate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.amber,
                      foregroundColor: AppColors.navy,
                      minimumSize: const Size.fromHeight(44),
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    icon: const Icon(LucideIcons.copyPlus, size: 17),
                    label: Text(
                      'Pakai lagi jadi daftar baru',
                      style: AppText.label.copyWith(color: AppColors.navy),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
