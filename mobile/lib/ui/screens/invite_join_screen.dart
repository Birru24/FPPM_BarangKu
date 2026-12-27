import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'daftar_detail_screen.dart';
import 'guest_pick_screen.dart';
import 'login_screen.dart';

/// Layar 9: Teman buka link (sesuai Gambar 12 & Figma 11 Teman buka link).
class InviteJoinScreen extends StatefulWidget {
  const InviteJoinScreen({super.key, required this.kode});

  final String kode;

  @override
  State<InviteJoinScreen> createState() => _InviteJoinScreenState();
}

class _InviteJoinScreenState extends State<InviteJoinScreen> {
  final _namaCtrl = TextEditingController();
  InvitePreview? _preview;
  bool _loading = true;
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final preview =
          await context.read<SessionController>().api.getInvitePreview(widget.kode);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _join() async {
    final session = context.read<SessionController>();
    final isLoggedIn = session.isLoggedIn;
    final guestName = _namaCtrl.text.trim();

    if (!isLoggedIn && guestName.isEmpty) {
      showSnack(context, 'Isi namamu dulu ya.', isError: true);
      return;
    }

    setState(() => _joining = true);
    try {
      final res = await session.api.joinInvite(
        widget.kode,
        userToken: session.token,
        guestName: isLoggedIn ? null : guestName,
      );
      if (!mounted) return;

      if (isLoggedIn) {
        await session.refreshHome();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => DaftarDetailScreen(daftarId: res.daftar.id)),
        );
      } else {
        await session.saveGuestToken(res.daftar.id, res.tokenAkses);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => GuestPickScreen(
              daftarId: res.daftar.id,
              guestToken: res.tokenAkses,
              guestName: res.anggota.namaTampil,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final p = _preview;

    return Scaffold(
      appBar: AppBar(title: const Text('Undangan daftar')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || p == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const BakoMascot(size: 100, mood: BakoMood.surprised),
                        const SizedBox(height: 16),
                        Text(_error ?? 'Undangan tidak tersedia',
                            textAlign: TextAlign.center, style: AppText.subtitle),
                        const SizedBox(height: 16),
                        PrimaryButton(label: 'Kembali', onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                  ),
                )
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: AppColors.bluePale,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(LucideIcons.link2,
                                          size: 15, color: AppColors.navy),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          AppConfig.shareUrl(p.kodeBagikan),
                                          style: AppText.caption.copyWith(color: AppColors.navy),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                // Kartu "Hai!" + Bako
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: AppColors.blueLight,
                                    borderRadius: BorderRadius.circular(AppRadius.card),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('Hai!', style: AppText.display),
                                            const SizedBox(height: 6),
                                            Text(
                                              '${p.pemilikNama} mengajakmu ke ${p.judul}.',
                                              style: AppText.subtitle,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const BakoMascot(size: 86, mood: BakoMood.happy),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: AppColors.blueLight),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(LucideIcons.calendar,
                                              size: 16, color: AppColors.navy),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${AppFormatters.rentangTanggal(p.tanggalBerangkat, p.tanggalPulang) ?? 'Jadwal fleksibel'} · ${p.totalBarang} barang',
                                            style: AppText.label,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          AvatarStack(names: p.anggotaNama, size: 26),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${p.anggotaNama.length} orang sudah gabung',
                                            style: AppText.caption,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                                if (session.isLoggedIn)
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.amberPale,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      'Kamu masuk sebagai ${session.currentUser!.nama}. Ketuk tombol di bawah untuk bergabung langsung ke daftar.',
                                      style: AppText.body,
                                    ),
                                  )
                                else ...[
                                  const Text('Siapa namamu?', style: AppText.label),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _namaCtrl,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _join(),
                                    decoration: const InputDecoration(hintText: 'Contoh: Jo'),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Cuma dipakai di daftar ini. Tidak perlu akun.',
                                    style: AppText.caption,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PrimaryButton(
                          label: 'Lihat daftar barang',
                          loading: _joining,
                          onPressed: _join,
                        ),
                        if (!session.isLoggedIn) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('Sudah punya akun?', style: AppText.caption),
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LoginScreen(
                                      onLoggedIn: () => Navigator.pop(context),
                                    ),
                                  ),
                                ),
                                child: const Text('Masuk'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }
}
