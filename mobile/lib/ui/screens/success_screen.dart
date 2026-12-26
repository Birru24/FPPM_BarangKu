import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'packing_screen.dart';

/// Layar 12: Tas sudah siap — mendukung selesai mengemas Berangkat maupun Pulang.
/// Hierarki aksi: 1 CTA utama + 2 aksi sekunder sejajar + 1 tautan kembali ke beranda.
class SuccessScreen extends StatefulWidget {
  const SuccessScreen({
    super.key,
    required this.daftar,
    this.isPulang = false,
  });

  final DaftarBawaan daftar;
  final bool isPulang;

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen> {
  bool _reminded = false;
  bool _archived = false;
  bool _busy = false;
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _entered = true);
    });
  }

  Future<void> _setReturnReminder() async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    setState(() => _busy = true);
    try {
      await session.api.createReminder(
        session.token!,
        daftarId: widget.daftar.id,
        judul: 'Cek barang sebelum pulang — ${widget.daftar.judul}',
        pesan:
            'Bako ingatkan untuk mengecek ulang ${widget.daftar.totalBarang} barang supaya tidak ada yang tertinggal saat pulang.',
      );
      await session.refreshNotifications();
      if (mounted) {
        setState(() => _reminded = true);
        showSnack(context, 'Pengingat sebelum pulang ditambahkan ke Notifikasi!');
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archiveAsTemplate() async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    setState(() => _busy = true);
    try {
      await session.api.setArsipDaftar(
        session.token!,
        widget.daftar.id,
        diarsipkan: true,
      );
      await session.refreshHome();
      if (mounted) {
        setState(() => _archived = true);
        showSnack(context, '"${widget.daftar.judul}" disimpan ke Arsip & Template!');
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openReturnPacking() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => PackingScreen(
          daftarId: widget.daftar.id,
          initialMode: PackingMode.pulang,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final isOwner =
        widget.daftar.anggotaUntukUser(session.currentUser?.id)?.isPemilik ?? false;

    return Scaffold(
      backgroundColor: AppColors.amberPale,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 48,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(height: 12),
                        // Bagian tengah: ilustrasi Bako + judul + ringkasan
                        AnimatedOpacity(
                          opacity: _entered ? 1 : 0,
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          child: AnimatedScale(
                            scale: _entered ? 1.0 : 0.94,
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            child: Column(
                              children: [
                                Container(
                                  width: 172,
                                  height: 172,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.blue,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.navy, width: 9),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.navy.withValues(alpha: 0.12),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: const BakoMascot(size: 124, mood: BakoMood.happy),
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  widget.isPulang ? 'Siap pulang!' : 'Tas sudah siap!',
                                  textAlign: TextAlign.center,
                                  style: AppText.display,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  widget.isPulang
                                      ? '${widget.daftar.totalBarang} barang aman di tas untuk dibawa pulang.\nHati-hati di jalan pulang dari ${widget.daftar.judul}!'
                                      : '${widget.daftar.totalBarang} barang aman di tas.\nBako ingatkan lagi sebelum kamu pulang dari ${widget.daftar.judul}.',
                                  textAlign: TextAlign.center,
                                  style: AppText.body.copyWith(
                                    color: AppColors.navy.withValues(alpha: 0.85),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    _SummaryChip(
                                      icon: LucideIcons.package,
                                      text: '${widget.daftar.totalBarang} barang',
                                    ),
                                    _SummaryChip(
                                      icon: LucideIcons.users,
                                      text: '${widget.daftar.jumlahAnggota} orang',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        // Bagian aksi bawah dengan hierarki visual yang rapi
                        Column(
                          children: [
                            if (!widget.isPulang && session.isLoggedIn) ...[
                              // 1. Primary CTA
                              PrimaryButton(
                                label: _reminded
                                    ? 'Pengingat pulang aktif'
                                    : 'Ingatkan aku sebelum pulang',
                                icon: _reminded ? LucideIcons.check : LucideIcons.bellRing,
                                backgroundColor: AppColors.navy,
                                foregroundColor: Colors.white,
                                loading: _busy,
                                onPressed: _reminded ? null : _setReturnReminder,
                              ),
                              const SizedBox(height: 10),
                              // 2. Secondary actions sejajar (2 kolom seimbang)
                              Row(
                                children: [
                                  Expanded(
                                    child: _SecondaryActionPill(
                                      label: 'Kemas pulang',
                                      icon: LucideIcons.house,
                                      backgroundColor: Colors.white,
                                      borderColor: AppColors.navy.withValues(alpha: 0.14),
                                      onTap: _openReturnPacking,
                                    ),
                                  ),
                                  if (isOwner) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _SecondaryActionPill(
                                        label: _archived ? 'Tersimpan' : 'Simpan template',
                                        icon: _archived
                                            ? LucideIcons.check
                                            : LucideIcons.layers,
                                        backgroundColor: AppColors.amber,
                                        borderColor: AppColors.amber,
                                        onTap: (_archived || _busy) ? null : _archiveAsTemplate,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ] else if (isOwner) ...[
                              PrimaryButton(
                                label: _archived
                                    ? 'Sudah disimpan di Template'
                                    : 'Arsipkan jadi template',
                                icon: _archived ? LucideIcons.check : LucideIcons.layers,
                                backgroundColor: AppColors.navy,
                                foregroundColor: Colors.white,
                                loading: _busy,
                                onPressed: _archived ? null : _archiveAsTemplate,
                              ),
                            ],
                            const SizedBox(height: 12),
                            // 3. Tertiary link
                            SizedBox(
                              width: double.infinity,
                              child: TextButton(
                                onPressed: () =>
                                    Navigator.popUntil(context, (r) => r.isFirst),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  foregroundColor: AppColors.navy,
                                ),
                                child: Text(
                                  'Kembali ke beranda',
                                  style: AppText.label.copyWith(
                                    color: AppColors.navy.withValues(alpha: 0.82),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SecondaryActionPill extends StatefulWidget {
  const _SecondaryActionPill({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  State<_SecondaryActionPill> createState() => _SecondaryActionPillState();
}

class _SecondaryActionPillState extends State<_SecondaryActionPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Listener(
      onPointerDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Material(
          color: enabled
              ? widget.backgroundColor
              : widget.backgroundColor.withValues(alpha: 0.55),
          shape: StadiumBorder(
            side: BorderSide(color: widget.borderColor, width: 1.2),
          ),
          child: InkWell(
            onTap: widget.onTap,
            customBorder: const StadiumBorder(),
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.icon, size: 16, color: AppColors.navy),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.label,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.navy.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.navy),
          const SizedBox(width: 6),
          Text(text, style: AppText.label.copyWith(fontSize: 13.5)),
        ],
      ),
    );
  }
}
