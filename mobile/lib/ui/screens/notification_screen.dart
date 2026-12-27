import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'archive_template_screen.dart';
import 'daftar_detail_screen.dart';

/// Layar Notifikasi (pengingat berangkat/pulang, aktivitas teman, info arsip template).
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await context.read<SessionController>().refreshNotifications();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    try {
      await session.api.markAllNotificationsRead(session.token!);
      await session.refreshNotifications();
      if (mounted) showSnack(context, 'Semua notifikasi ditandai sudah dibaca.');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _openNotif(AppNotification notif) async {
    final session = context.read<SessionController>();
    if (session.token != null && !notif.sudahDibaca) {
      await session.api.markNotificationRead(session.token!, notif.id);
      await session.refreshNotifications();
    }
    if (!mounted) return;
    if (notif.tipe == 'arsip') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ArchiveTemplateScreen()),
      );
      if (mounted) _refresh();
    } else if (notif.daftarId != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DaftarDetailScreen(daftarId: notif.daftarId!)),
      );
      if (mounted) _refresh();
    }
  }

  Future<void> _deleteNotif(AppNotification notif) async {
    final session = context.read<SessionController>();
    if (session.token == null) return;
    try {
      await session.api.deleteNotification(session.token!, notif.id);
      await session.refreshNotifications();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  IconData _iconFor(String tipe) {
    switch (tipe) {
      case 'pengingat':
        return LucideIcons.bellRing;
      case 'grup':
        return LucideIcons.users;
      case 'arsip':
        return LucideIcons.layers;
      default:
        return LucideIcons.info;
    }
  }

  Color _colorFor(String tipe) {
    switch (tipe) {
      case 'pengingat':
        return AppColors.amberPale;
      case 'grup':
        return AppColors.blueLight;
      case 'arsip':
        return AppColors.blueLight;
      default:
        return AppColors.bluePale;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final items = session.notifications;
    final hasUnread = session.unreadNotifCount > 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Tandai dibaca'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: items.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(28),
                      children: const [
                        SizedBox(height: 48),
                        Center(child: BakoMascot(size: 110, mood: BakoMood.smile)),
                        SizedBox(height: 18),
                        Text(
                          'Belum ada notifikasi',
                          textAlign: TextAlign.center,
                          style: AppText.title,
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Pengingat berangkat, aktivitas teman memilih barang, dan info arsip akan muncul di sini.',
                          textAlign: TextAlign.center,
                          style: AppText.bodyMuted,
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final n = items[idx];
                        return Dismissible(
                          key: ValueKey('notif_${n.id}'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => _deleteNotif(n),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: AppColors.dangerPale,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(LucideIcons.trash2, color: AppColors.danger),
                          ),
                          child: InkWell(
                            onTap: () => _openNotif(n),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: n.sudahDibaca
                                    ? Colors.white
                                    : AppColors.bluePale.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: n.sudahDibaca ? AppColors.blueLight : AppColors.navy.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: _colorFor(n.tipe),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(_iconFor(n.tipe), size: 20, color: AppColors.navy),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(n.judul, style: AppText.subtitle),
                                            ),
                                            if (!n.sudahDibaca)
                                              Container(
                                                width: 8,
                                                height: 8,
                                                margin: const EdgeInsets.only(left: 6),
                                                decoration: const BoxDecoration(
                                                  color: AppColors.navy,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(n.pesan, style: AppText.bodyMuted),
                                        const SizedBox(height: 6),
                                        Text(
                                          _relativeTime(n.dibuat),
                                          style: AppText.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
