import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../sheets/item_sheet.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'daftar_detail_screen.dart';
import 'success_screen.dart';

enum PackingMode { berangkat, pulang }

/// Layar 11: Mengemas — mendukung mode **Berangkat** dan **Pulang**
/// (mengemas ulang barang bawaan + menambah barang baru yang dibeli saat perjalanan).
class PackingScreen extends StatefulWidget {
  const PackingScreen({
    super.key,
    required this.daftarId,
    this.initialMode = PackingMode.berangkat,
  });

  final int daftarId;
  final PackingMode initialMode;

  @override
  State<PackingScreen> createState() => _PackingScreenState();
}

class _PackingScreenState extends State<PackingScreen> {
  late PackingMode _mode;
  DaftarBawaan? _daftar;
  Anggota? _me;
  bool _loading = true;
  Timer? _pollTimer;

  bool get _isPulang => _mode == PackingMode.pulang;
  String get _modeKey => _isPulang ? 'pulang' : 'berangkat';

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<SessionController>().markPackingStarted(widget.daftarId);
      }
    });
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
      final res =
          await context.read<SessionController>().api.getDaftarDetail(token, widget.daftarId);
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

  bool _isItemChecked(Barang b) => _isPulang ? b.sudahDikemasPulang : b.sudahDikemas;

  Future<void> _toggleKemas(Barang b) async {
    final token = _token;
    if (token == null) return;
    try {
      await context.read<SessionController>().api.toggleKemas(
            token,
            b.id,
            mode: _modeKey,
          );
      await _load(silent: true);
      final d = _daftar;
      if (d != null && mounted) {
        final done = _isPulang ? d.semuaDikemasPulang : d.semuaDikemas;
        if (done) _openSuccess(d);
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _addReturnItem() async {
    final d = _daftar;
    final token = _token;
    if (d == null || token == null) return;
    final added = await showItemSheet(
      context,
      daftarId: d.id,
      daftarJudul: d.judul,
      authToken: token,
      dariModePulang: _isPulang,
    );
    if (added == true && mounted) {
      await _load(silent: true);
      if (mounted) {
        showSnack(context, 'Barang baru ditambahkan ke daftar pulang.');
      }
    }
  }

  Future<void> _resetCentang() async {
    final token = context.read<SessionController>().token;
    final d = _daftar;
    if (token == null || d == null) return;
    try {
      final updated = await context.read<SessionController>().api.resetKemas(
            token,
            d.id,
            mode: _modeKey,
          );
      if (mounted) {
        setState(() => _daftar = updated);
        showSnack(
          context,
          _isPulang ? 'Centang kemas pulang sudah direset.' : 'Centang kemas berangkat sudah direset.',
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  void _openSuccess(DaftarBawaan d) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SuccessScreen(daftar: d, isPulang: _isPulang),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _daftar;
    final belum = d?.barang.where((b) => !_isItemChecked(b)).toList() ?? [];
    final sudah = d?.barang.where(_isItemChecked).toList() ?? [];
    final doneCount = d == null ? 0 : (_isPulang ? d.jumlahDikemasPulang : d.jumlahDikemas);
    final progress = d == null ? 0.0 : (_isPulang ? d.progresDikemasPulang : d.progresDikemas);
    final allDone = d != null && (_isPulang ? d.semuaDikemasPulang : d.semuaDikemas);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali ke beranda',
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
        ),
        title: Text(_isPulang ? 'Mengemas pulang' : 'Mengemas'),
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
                // Switcher mode Berangkat | Pulang
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.bluePale,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModeTab(
                            label: 'Berangkat',
                            icon: LucideIcons.backpack,
                            active: !_isPulang,
                            onTap: () => setState(() => _mode = PackingMode.berangkat),
                          ),
                        ),
                        Expanded(
                          child: _ModeTab(
                            label: 'Pulang',
                            icon: LucideIcons.house,
                            active: _isPulang,
                            onTap: () => setState(() => _mode = PackingMode.pulang),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      children: [
                        // Kartu progres
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: _isPulang ? AppColors.navy : AppColors.navy,
                            borderRadius: BorderRadius.circular(AppRadius.card),
                          ),
                          child: Row(
                            children: [
                              ProgressRing(
                                value: progress,
                                label: '$doneCount/${d.totalBarang}',
                                size: 64,
                                trackColor: Colors.white.withValues(alpha: 0.2),
                                progressColor: _isPulang ? AppColors.blueLight : AppColors.amber,
                                textColor: Colors.white,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      allDone
                                          ? (_isPulang
                                              ? 'Semua siap dibawa pulang!'
                                              : 'Semua sudah masuk!')
                                          : belum.length <= 3
                                              ? 'Sedikit lagi!'
                                              : (_isPulang
                                                  ? 'Cek barang sebelum pulang'
                                                  : 'Yuk mulai mengemas'),
                                      style: AppText.title.copyWith(color: Colors.white),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _isPulang
                                          ? 'Centang ulang barang berangkat & tambahkan barang baru yang dibeli.'
                                          : 'Ketuk barang saat masuk tas.',
                                      style: AppText.caption.copyWith(
                                        color: Colors.white.withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              BakoMascot(
                                size: 54,
                                mood: allDone
                                    ? BakoMood.happy
                                    : _isPulang
                                        ? BakoMood.surprised
                                        : BakoMood.smile,
                              ),
                            ],
                          ),
                        ),
                        // Tombol tambah barang baru (oleh-oleh / belanjaan) saat mode Pulang
                        if (_isPulang) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _addReturnItem,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              backgroundColor: AppColors.amberPale,
                              foregroundColor: AppColors.navy,
                              side: const BorderSide(color: AppColors.amber, width: 1.3),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(LucideIcons.shoppingBag, size: 18),
                            label: const Text(
                              'Tambah barang baru (oleh-oleh / belanjaan)',
                              style: AppText.label,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _isPulang ? 'Belum masuk tas (pulang)' : 'Belum masuk tas',
                                style: AppText.subtitle,
                              ),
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
                              color: AppColors.blueLight,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                const BakoMascot(size: 46, mood: BakoMood.happy),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _isPulang
                                        ? 'Semua barang bawaan & belanjaan sudah aman masuk tas pulang!'
                                        : 'Tidak ada barang tersisa. Semua sudah aman di tas!',
                                    style: AppText.body,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (final b in belum) ...[
                            _PackItemTile(
                              barang: b,
                              checked: false,
                              myToken: _me?.tokenAkses,
                              onTap: () => _toggleKemas(b),
                            ),
                            const SizedBox(height: 8),
                          ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _isPulang ? 'Sudah masuk tas pulang' : 'Sudah di tas',
                                style: AppText.subtitle,
                              ),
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
                            checked: true,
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
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    border: Border(
                      top: BorderSide(color: AppColors.border.withValues(alpha: 0.5)),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DaftarDetailScreen(daftarId: d.id),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              backgroundColor: AppColors.bluePale,
                              foregroundColor: AppColors.navy,
                              side: BorderSide.none,
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(LucideIcons.list, size: 17),
                            label: const Text(
                              'Detail barang',
                              style: AppText.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: PrimaryButton(
                            height: 50,
                            label: _isPulang ? 'Selesai pulang' : 'Selesai mengemas',
                            onPressed: () {
                              if (allDone) {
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
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.navy : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: active ? Colors.white : AppColors.navy),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppText.label.copyWith(
                color: active ? Colors.white : AppColors.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackItemTile extends StatelessWidget {
  const _PackItemTile({
    required this.barang,
    required this.checked,
    required this.myToken,
    required this.onTap,
  });

  final Barang barang;
  final bool checked;
  final String? myToken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
