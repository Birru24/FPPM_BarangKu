import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';

/// Layar 8: Sheet Ajak teman (link daftar, salin, WhatsApp, sakelar Link aktif, daftar teman).
Future<DaftarBawaan?> showShareSheet(
  BuildContext context, {
  required DaftarBawaan daftar,
  required bool isOwner,
}) {
  return showModalBottomSheet<DaftarBawaan>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
    ),
    builder: (_) => _ShareSheetBody(daftar: daftar, isOwner: isOwner),
  );
}

class _ShareSheetBody extends StatefulWidget {
  const _ShareSheetBody({required this.daftar, required this.isOwner});

  final DaftarBawaan daftar;
  final bool isOwner;

  @override
  State<_ShareSheetBody> createState() => _ShareSheetBodyState();
}

class _ShareSheetBodyState extends State<_ShareSheetBody> {
  late DaftarBawaan _daftar;
  bool _toggling = false;

  @override
  void initState() {
    super.initState();
    _daftar = widget.daftar;
  }

  String get _link => AppConfig.shareUrl(_daftar.kodeBagikan);

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (mounted) showSnack(context, 'Link disalin: $_link');
  }

  Future<void> _sendWhatsApp() async {
    final msg = Uri.encodeComponent(
      'Yuk pilih barang bawaan untuk ${_daftar.judul} di BarangKu!\n$_link\n(Kode: ${_daftar.kodeBagikan})',
    );
    final waUri = Uri.parse('https://wa.me/?text=$msg');
    if (await canLaunchUrl(waUri)) {
      await launchUrl(waUri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      showSnack(context, 'WhatsApp tidak ditemukan. Link sudah siap disalin.', isError: true);
    }
  }

  Future<void> _toggleLinkAktif(bool val) async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    setState(() => _toggling = true);
    try {
      final updated = await session.api.updateDaftar(
        session.token!,
        _daftar.id,
        linkAktif: val,
      );
      setState(() => _daftar = updated);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final temanNames = _daftar.teman.map((e) => e.namaTampil).toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
            Row(
              children: [
                const BakoMascot(size: 42, mood: BakoMood.smile),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ajak teman', style: AppText.title),
                      Text('Mereka bisa pilih barang tanpa login.', style: AppText.caption),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context, _daftar),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.bluePale,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.link2, size: 18, color: AppColors.navy),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _link,
                      style: AppText.body.copyWith(fontSize: 13.5),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _copyLink,
                    icon: const Icon(LucideIcons.copy, size: 18, color: AppColors.navy),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Kirim lewat WhatsApp',
              icon: LucideIcons.messageCircle,
              backgroundColor: AppColors.amber,
              foregroundColor: AppColors.navy,
              onPressed: _daftar.linkAktif ? _sendWhatsApp : null,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Link aktif', style: AppText.label),
                      Text(
                        'Matikan kalau tidak mau ada yang gabung lagi.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _daftar.linkAktif,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppColors.navy,
                  onChanged: (widget.isOwner && !_toggling) ? _toggleLinkAktif : null,
                ),
              ],
            ),
            if (temanNames.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 12),
              Row(
                children: [
                  AvatarStack(names: temanNames, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${temanNames.join(', ')} sudah bergabung',
                      style: AppText.caption.copyWith(color: AppColors.navy),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
