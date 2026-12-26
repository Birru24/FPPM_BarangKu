import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/common_widgets.dart';
import 'success_screen.dart';

/// Layar 11: Mengemas (sesuai Gambar 14 & Figma 13 Mengemas).
class PackingScreen extends StatefulWidget {
  const PackingScreen({super.key, required this.daftarId});

  final int daftarId;

  @override
  State<PackingScreen> createState() => _PackingScreenState();
}

class _PackingScreenState extends State<PackingScreen> {
  DaftarBawaan? _daftar;
  Anggota? _me;
  bool _loading = true;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  String? get _token => context.read<SessionController>().tokenForDaftar(widget.daftarId);

  Future<void> _load({bool silent = false}) async {
    final token = _token;
    if (token == null) return;
    try {
      final res = await context.read<SessionController>().api.getDaftarDetail(token, widget.daftarId);
      if (!mounted) return;
      setState(() {
        _daftar = res.daftar;
        _me = res.me;
        _loading = false;
      });
    } catch (e) {
      if (!silent && mounted) {
        setState(() => _loading = false);
        showSnack(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _toggleKemas(Barang b) async {
    final token = _token;
    if (token == null) return;
    try {
      await context.read<SessionController>().api.toggleKemas(token, b.id);
      await _load(silent: true);
      final d = _daftar;
      if (d != null && d.semuaDikemas && mounted) {
        _openSuccess(d);
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _resetCentang() async {
    final token = context.read<SessionController>().token;
    final d = _daftar;
    if (token == null || d == null) return;
    try {
      final updated = await context.read<SessionController>().api.resetKemas(token, d.id);
      if (mounted) {
        setState(() => _daftar = updated);
        showSnack(context, 'Semua centang sudah direset.');
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  void _openSuccess(DaftarBawaan d) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => SuccessScreen(daftar: d)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _daftar;
    final belum = d?.barang.where((b) => !b.sudahDikemas).toList() ?? [];
    final sudah = d?.barang.where((b) => b.sudahDikemas).toList() ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mengemas'),
        actions: [
          if (_me?.isPemilik == true && sudah.isNotEmpty)
            TextButton(
              onPressed: _resetCentang,
              child: const Text('Reset'),
            ),
        ],
      ),
      body: _loading || d == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      children: [
                        // Kartu progres biru tua "Sedikit lagi!" (Gambar 14)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppColors.navy,
                            borderRadius: BorderRadius.circular(AppRadius.card),
                          ),
                          child: Row(
                            children: [
                              ProgressRing(
                                value: d.progresDikemas,
                                label: '${d.jumlahDikemas}/${d.totalBarang}',
                                size: 64,
                                trackColor: Colors.white.withValues(alpha: 0.2),
                                progressColor: AppColors.amber,
                                textColor: Colors.white,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d.semuaDikemas
                                          ? 'Semua sudah masuk!'
                                          : belum.length <= 3
                                              ? 'Sedikit lagi!'
                                              : 'Yuk mulai mengemas',
                                      style: AppText.title.copyWith(color: Colors.white),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Ketuk barang saat masuk tas.',
                                      style: AppText.caption.copyWith(
                                        color: Colors.white.withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Belum masuk tas', style: AppText.subtitle),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.amber,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${belum.length}',
                                style: AppText.caption.copyWith(
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (belum.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.mint,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Text(
                              'Tidak ada barang tersisa. Semua sudah aman di tas!',
                              style: AppText.body,
                            ),
                          )
                        else
                          for (final b in belum) ...[
                            _PackItemTile(
                              barang: b,
                              myToken: _me?.tokenAkses,
                              onTap: () => _toggleKemas(b),
                            ),
                            const SizedBox(height: 8),
                          ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Sudah di tas', style: AppText.subtitle),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.bluePale,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${sudah.length}',
                                style: AppText.caption.copyWith(
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (final b in sudah) ...[
                          _PackItemTile(
                            barang: b,
                            myToken: _me?.tokenAkses,
                            onTap: () => _toggleKemas(b),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (sudah.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.blueLight,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                const Icon(LucideIcons.check, size: 16, color: AppColors.navy),
                                const SizedBox(width: 8),
                                Text(
                                  '${sudah.length} barang sudah aman di tas',
                                  style: AppText.caption.copyWith(
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: SafeArea(
                    top: false,
                    child: PrimaryButton(
                      label: 'Selesai mengemas',
                      onPressed: () {
                        if (d.semuaDikemas) {
                          _openSuccess(d);
                        } else {
                          showSnack(
                            context,
                            'Masih ada ${belum.length} barang yang belum masuk tas.',
                          );
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _PackItemTile extends StatelessWidget {
  const _PackItemTile({
    required this.barang,
    required this.myToken,
    required this.onTap,
  });

  final Barang barang;
  final String? myToken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final checked = barang.sudahDikemas;
    final pembawa = barang.pembawa;
    final carrierText = pembawa == null
        ? 'belum ada pembawa'
        : pembawa.token == myToken
            ? 'dibawa kamu'
            : 'dibawa ${pembawa.nama}';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: checked ? Colors.white.withValues(alpha: 0.72) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.blueLight),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: checked ? AppColors.navy : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: checked ? AppColors.navy : AppColors.border,
                  width: 1.8,
                ),
              ),
              child: checked
                  ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            ItemThumb(foto: barang.foto, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    barang.nama,
                    style: AppText.subtitle.copyWith(
                      decoration: checked ? TextDecoration.lineThrough : null,
                      color: checked ? AppColors.muted : AppColors.navy,
                    ),
                  ),
                  Text('${barang.jumlah} buah · $carrierText', style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
