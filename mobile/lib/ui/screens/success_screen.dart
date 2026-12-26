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

  Future<void> _setReturnReminder() async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    setState(() => _busy = true);
    try {
      await session.api.createReminder(
        session.token!,
        daftarId: widget.daftar.id,
        judul: 'Cek barang sebelum pulang — ${widget.daftar.judul}',
        pesan: 'Bako ingatkan untuk mengecek ulang ${widget.daftar.totalBarang} barang supaya tidak ada yang tertinggal saat pulang.',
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

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final isOwner = widget.daftar.anggotaUntukUser(session.currentUser?.id)?.isPemilik ?? false;

    return Scaffold(
      backgroundColor: AppColors.amberPale,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 176,
                height: 176,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.navy, width: 10),
                ),
                child: const BakoMascot(size: 126, mood: BakoMood.happy),
              ),
              const SizedBox(height: 24),
              Text(
                widget.isPulang ? 'Siap pulang!' : 'Tas sudah siap!',
                style: AppText.display,
              ),
              const SizedBox(height: 10),
              Text(
                widget.isPulang
                    ? '${widget.daftar.totalBarang} barang aman di tas untuk dibawa pulang.\nHati-hati di jalan pulang dari ${widget.daftar.judul}!'
                    : '${widget.daftar.totalBarang} barang aman di tas.\nBako ingatkan lagi sebelum kamu pulang dari ${widget.daftar.judul}.',
                textAlign: TextAlign.center,
                style: AppText.body,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SummaryChip('${widget.daftar.totalBarang} barang'),
                  const SizedBox(width: 10),
                  _SummaryChip('${widget.daftar.jumlahAnggota} orang'),
                ],
              ),
              const Spacer(),
              if (!widget.isPulang && session.isLoggedIn) ...[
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
                PrimaryButton(
                  label: 'Kemas untuk pulang',
                  icon: LucideIcons.house,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.navy,
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PackingScreen(
                          daftarId: widget.daftar.id,
                          initialMode: PackingMode.pulang,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
              if (isOwner) ...[
                PrimaryButton(
                  label: _archived
                      ? 'Sudah disimpan di Template'
                      : 'Arsipkan jadi template',
                  icon: _archived ? LucideIcons.check : LucideIcons.layers,
                  backgroundColor: widget.isPulang ? AppColors.navy : AppColors.amber,
                  foregroundColor: widget.isPulang ? Colors.white : AppColors.navy,
                  loading: _busy,
                  onPressed: _archived ? null : _archiveAsTemplate,
                ),
                const SizedBox(height: 10),
              ],
              TextButton(
                onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                child: const Text('Kembali ke beranda'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(text, style: AppText.label),
    );
  }
}
