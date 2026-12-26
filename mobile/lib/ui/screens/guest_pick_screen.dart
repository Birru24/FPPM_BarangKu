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

/// Layar 10: Teman pilih barang (sesuai Gambar 13 & Figma 12 Teman pilih barang).
class GuestPickScreen extends StatefulWidget {
  const GuestPickScreen({
    super.key,
    required this.daftarId,
    required this.guestToken,
    required this.guestName,
  });

  final int daftarId;
  final String guestToken;
  final String guestName;

  @override
  State<GuestPickScreen> createState() => _GuestPickScreenState();
}

class _GuestPickScreenState extends State<GuestPickScreen> {
  DaftarBawaan? _daftar;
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

  Future<void> _load({bool silent = false}) async {
    try {
      final res = await context
          .read<SessionController>()
          .api
          .getDaftarDetail(widget.guestToken, widget.daftarId);
      if (!mounted) return;
      setState(() {
        _daftar = res.daftar;
        _loading = false;
      });
    } catch (e) {
      if (!silent && mounted) {
        setState(() => _loading = false);
        showSnack(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _toggleBawa(Barang barang) async {
    try {
      await context.read<SessionController>().api.toggleBawa(widget.guestToken, barang.id);
      await _load(silent: true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _addItem() async {
    final d = _daftar;
    if (d == null) return;
    final added = await showItemSheet(
      context,
      daftarId: d.id,
      daftarJudul: d.judul,
      authToken: widget.guestToken,
    );
    if (added == true && mounted) await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final d = _daftar;
    final unclaimed = d?.barang.where((b) => b.pembawa == null || b.pembawa!.token == widget.guestToken).toList() ?? [];
    final takenByOthers = d?.barang.where((b) => b.pembawa != null && b.pembawa!.token != widget.guestToken).toList() ?? [];
    final myCount = d?.jumlahDibawaToken(widget.guestToken) ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(d?.judul ?? 'Pilih barang')),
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
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.amberPale,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              const BakoMascot(size: 46, mood: BakoMood.smile),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Hai ${widget.guestName}! Pilih barang yang kamu bawa. Teman lain langsung lihat pilihanmu.',
                                  style: AppText.body,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Belum ada yang bawa', style: AppText.subtitle),
                            ),
                            Text('${unclaimed.length}', style: AppText.caption),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final b in unclaimed) ...[
                          _GuestItemCard(
                            barang: b,
                            isMine: b.pembawa?.token == widget.guestToken,
                            onTap: () => _toggleBawa(b),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (takenByOthers.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Expanded(
                                child: Text('Sudah ada yang bawa', style: AppText.subtitle),
                              ),
                              Text('${takenByOthers.length}', style: AppText.caption),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final b in takenByOthers) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: AppColors.blueLight),
                              ),
                              child: Row(
                                children: [
                                  ItemThumb(foto: b.foto, size: 46),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(b.nama, style: AppText.subtitle),
                                        Text(
                                          '${b.jumlah} buah · dibawa ${b.pembawa!.nama}',
                                          style: AppText.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  MemberAvatar(
                                    name: b.pembawa!.nama,
                                    size: 32,
                                    backgroundColor: AppColors.bluePale,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _addItem,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            side: const BorderSide(color: AppColors.blueLight),
                            shape: const StadiumBorder(),
                            backgroundColor: Colors.white,
                          ),
                          icon: const Icon(LucideIcons.plus, size: 17),
                          label: const Text('Tambah barang lain', style: AppText.label),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: SafeArea(
                    top: false,
                    child: PrimaryButton(
                      label: 'Simpan pilihan ($myCount)',
                      onPressed: () {
                        showSnack(context, 'Pilihan tersimpan di server!');
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DaftarDetailScreen(daftarId: d.id),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _GuestItemCard extends StatelessWidget {
  const _GuestItemCard({
    required this.barang,
    required this.isMine,
    required this.onTap,
  });

  final Barang barang;
  final bool isMine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isMine ? AppColors.amber : AppColors.blueLight, width: isMine ? 1.6 : 1),
      ),
      child: Row(
        children: [
          ItemThumb(foto: barang.foto, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(barang.nama, style: AppText.subtitle),
                Text('${barang.jumlah} buah', style: AppText.caption),
              ],
            ),
          ),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(99),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isMine ? AppColors.amber : AppColors.bluePale,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isMine) ...[
                    const Icon(LucideIcons.check, size: 14, color: AppColors.navy),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    isMine ? 'Aku bawa' : '+ Bawa',
                    style: AppText.caption.copyWith(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w800,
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
