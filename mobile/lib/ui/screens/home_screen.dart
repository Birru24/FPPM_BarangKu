import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'archive_template_screen.dart';
import 'daftar_detail_screen.dart';
import 'daftar_form_screen.dart';
import 'invite_join_screen.dart';
import 'notification_screen.dart';
import 'packing_screen.dart';
import 'profile_screen.dart';

/// Layar 3 (Beranda kosong) & Layar 4 (Beranda terisi) sesuai Gambar 6 & 7.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<void> _refresh() async {
    try {
      await context.read<SessionController>().refreshHome();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _openCreateDaftar() async {
    final created = await Navigator.push<DaftarBawaan>(
      context,
      MaterialPageRoute(builder: (_) => const DaftarFormScreen()),
    );
    if (created != null && mounted) {
      await _refresh();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DaftarDetailScreen(daftarId: created.id)),
      );
      if (mounted) _refresh();
    }
  }

  Future<void> _openDetail(int daftarId, {bool openAddItem = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DaftarDetailScreen(
          daftarId: daftarId,
          openAddItemOnLoad: openAddItem,
        ),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _openPacking(DaftarBawaan daftar, {PackingMode mode = PackingMode.berangkat}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PackingScreen(daftarId: daftar.id, initialMode: mode),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _openJoinCodeDialog() async {
    final ctrl = TextEditingController();
    final kode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka link / kode teman'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Masukkan kode, misal: x7k2p'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Buka'),
          ),
        ],
      ),
    );
    if (kode != null && kode.isNotEmpty && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InviteJoinScreen(kode: kode)),
      );
      if (mounted) _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final user = session.currentUser;
    final lists = session.daftarList;
    final archivedFinished = session.archivedList.where((d) => d.semuaDikemasPulang).toList();

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isEmpty = lists.isEmpty && archivedFinished.isEmpty;

    return Scaffold(
      floatingActionButton: isEmpty
          ? null
          : FloatingActionButton(
              backgroundColor: AppColors.amber,
              foregroundColor: AppColors.navy,
              shape: const CircleBorder(),
              onPressed: _openCreateDaftar,
              child: const Icon(LucideIcons.plus, size: 26),
            ),
      body: SafeArea(
        child: Column(
          children: [
            // Sticky Top Bar melengkung dengan bayangan lembut (tidak ikut di-scroll)
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const BakoMascot(size: 46, mood: BakoMood.smile),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Halo, ${user.nama}!',
                          style: AppText.headline.copyWith(fontSize: 22),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppFormatters.hariTanggal(DateTime.now()),
                          style: AppText.body.copyWith(
                            fontSize: 13.5,
                            color: AppColors.navy.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Tombol lonceng notifikasi bulat biru muda dengan titik navy berbingkai putih
                  InkWell(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationScreen()),
                      );
                      if (mounted) _refresh();
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.blueLight,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.navy.withValues(alpha: 0.06),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(LucideIcons.bell, size: 21, color: AppColors.navy),
                          if (session.unreadNotifCount > 0)
                            Positioned(
                              top: 9,
                              right: 9,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.8),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ProfileScreen()),
                      );
                      if (mounted) _refresh();
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: MemberAvatar(
                      name: user.nama,
                      size: 44,
                      backgroundColor: AppColors.amber,
                      photo: user.fotoProfil,
                    ),
                  ),
                ],
              ),
            ),
            // Konten utama yang bisa di-scroll
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                  children: [
                    if (isEmpty)
                      _EmptyHomeContent(
                        onCreate: _openCreateDaftar,
                        onJoinCode: _openJoinCodeDialog,
                      )
                    else
                      _FilledHomeContent(
                        user: user,
                        lists: lists,
                        archivedFinished: archivedFinished,
                        startedPackingIds: session.startedPackingIds,
                        onOpenDetail: _openDetail,
                        onOpenPacking: _openPacking,
                        onCreate: _openCreateDaftar,
                        onOpenTemplates: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ArchiveTemplateScreen()),
                          );
                          if (mounted) _refresh();
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHomeContent extends StatelessWidget {
  const _EmptyHomeContent({
    required this.onCreate,
    required this.onJoinCode,
  });

  final VoidCallback onCreate;
  final VoidCallback onJoinCode;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        Container(
          width: 170,
          height: 170,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.blue,
            shape: BoxShape.circle,
          ),
          child: const BakoMascot(size: 120, mood: BakoMood.happy),
        ),
        const SizedBox(height: 22),
        const Text('Belum ada daftar', style: AppText.headline),
        const SizedBox(height: 8),
        const Text(
          'Bikin daftar bawaan pertamamu, lalu ajak teman pilih siapa bawa apa.',
          textAlign: TextAlign.center,
          style: AppText.bodyMuted,
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          label: 'Buat daftar pertama',
          icon: LucideIcons.plus,
          onPressed: onCreate,
        ),
        const SizedBox(height: 24),
        InkWell(
          onTap: onJoinCode,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.blueLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                BakoMascot(size: 46, mood: BakoMood.surprised),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Diajak teman?', style: AppText.subtitle),
                      SizedBox(height: 2),
                      Text(
                        'Buka link dari temanmu atau ketuk di sini untuk memasukkan kode.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FilledHomeContent extends StatelessWidget {
  const _FilledHomeContent({
    required this.user,
    required this.lists,
    required this.archivedFinished,
    required this.startedPackingIds,
    required this.onOpenDetail,
    required this.onOpenPacking,
    required this.onCreate,
    required this.onOpenTemplates,
  });

  final AppUser user;
  final List<DaftarBawaan> lists;
  final List<DaftarBawaan> archivedFinished;
  final Set<int> startedPackingIds;
  final void Function(int id, {bool openAddItem}) onOpenDetail;
  final void Function(DaftarBawaan d, {PackingMode mode}) onOpenPacking;
  final VoidCallback onCreate;
  final VoidCallback onOpenTemplates;

  bool _isOngoingToday(DaftarBawaan d) {
    final start = d.tanggalBerangkat;
    if (start == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDay = DateTime(start.year, start.month, start.day);
    final end = d.tanggalPulang;
    final endDay = end == null ? startDay : DateTime(end.year, end.month, end.day);
    return !today.isBefore(startDay) && !today.isAfter(endDay);
  }

  /// Prioritas box kuning di Beranda:
  /// 1. Perjalanan yang sedang berlangsung hari ini (selama belum selesai kemas pulang)
  ///    -> bisa langsung akses "Kemas sebelum pulang" jika berangkat sudah selesai.
  /// 2. Perjalanan terdekat yang belum selesai mengemas berangkat (`!d.semuaDikemas`).
  /// Perjalanan yang sudah selesai mengemas pulang tidak pernah tampil di box kuning.
  DaftarBawaan? _pickHeroTrip() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 1. Cek perjalanan yang sedang berlangsung hari ini dan belum selesai kemas pulang
    final ongoing = lists
        .where((d) => _isOngoingToday(d) && !d.semuaDikemasPulang)
        .toList();
    if (ongoing.isNotEmpty) {
      ongoing.sort((a, b) => a.tanggalBerangkat!.compareTo(b.tanggalBerangkat!));
      return ongoing.first;
    }

    // 2. Perjalanan terdekat yang belum selesai mengemas berangkat
    final unfinished = lists.where((d) => !d.semuaDikemas).toList();
    if (unfinished.isEmpty) return null;

    int rank(DaftarBawaan d) {
      final t = d.tanggalBerangkat;
      if (t == null) return 2;
      final day = DateTime(t.year, t.month, t.day);
      if (!day.isBefore(today)) return 0; // Mendatang
      return 1; // Sudah lewat tapi belum selesai kemas
    }

    unfinished.sort((a, b) {
      final ra = rank(a);
      final rb = rank(b);
      if (ra != rb) return ra.compareTo(rb);
      final ta = a.tanggalBerangkat;
      final tb = b.tanggalBerangkat;
      if (ta != null && tb != null) {
        final cmp = ta.compareTo(tb);
        if (cmp != 0) return cmp;
      }
      return b.dibuat.compareTo(a.dibuat);
    });

    return unfinished.first;
  }

  @override
  Widget build(BuildContext context) {
    final primary = _pickHeroTrip();
    final primaryIsOngoingReturn =
        primary != null && _isOngoingToday(primary) && primary.semuaDikemas;
    final primaryInPackingStage = primary != null &&
        primary.totalBarang > 0 &&
        !primaryIsOngoingReturn &&
        (primary.jumlahDikemas > 0 || startedPackingIds.contains(primary.id));
    // Daftar lain = perjalanan mendatang lainnya + arsip perjalanan yang sudah selesai pulang
    final upcomingOthers = primary == null
        ? lists
        : lists.where((d) => d.id != primary.id).toList();
    final others = [...upcomingOthers, ...archivedFinished];

    final String heroSubtitle = primary == null
        ? ''
        : primary.totalBarang == 0
            ? 'Belum ada barang · ${primary.jumlahAnggota} orang'
            : primaryIsOngoingReturn
                ? '${primary.totalBarang - primary.jumlahDikemasPulang} barang belum masuk tas pulang'
                : primaryInPackingStage
                    ? '${primary.totalBarang - primary.jumlahDikemas} barang lagi belum masuk tas'
                    : '${primary.totalBarang} barang · ${primary.jumlahAnggota} orang';

    final double heroRingValue = primary == null
        ? 0
        : primary.totalBarang == 0
            ? 0
            : primaryIsOngoingReturn
                ? primary.progresDikemasPulang
                : primaryInPackingStage
                    ? primary.progresDikemas
                    : primary.progresDibawa;

    final String heroRingLabel = primary == null
        ? '0/0'
        : primary.totalBarang == 0
            ? '0'
            : primaryIsOngoingReturn
                ? '${primary.jumlahDikemasPulang}/${primary.totalBarang}'
                : primaryInPackingStage
                    ? '${primary.jumlahDikemas}/${primary.totalBarang}'
                    : '${primary.jumlahDibawa}/${primary.totalBarang}';

    final String heroRingSublabel = primary == null
        ? ''
        : primary.totalBarang == 0
            ? 'barang'
            : primaryIsOngoingReturn
                ? 'pulang'
                : primaryInPackingStage
                    ? 'dikemas'
                    : 'dibawa';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (primary != null) ...[
          // Kartu perjalanan saat ini (berlangsung) atau terdekat yang belum selesai mengemas (Amber)
          InkWell(
            onTap: () => onOpenDetail(primary.id),
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 18, 20),
              decoration: BoxDecoration(
                color: AppColors.amber,
                borderRadius: BorderRadius.circular(AppRadius.card),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.amber.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.navy,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                primaryIsOngoingReturn
                                    ? LucideIcons.mapPin
                                    : LucideIcons.calendar,
                                size: 13,
                                color: AppColors.amber,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                primaryIsOngoingReturn
                                    ? 'Sedang berlangsung'
                                    : AppFormatters.countdownBerangkat(
                                        primary.tanggalBerangkat),
                                style: AppText.caption.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          primary.judul,
                          style: AppText.headline.copyWith(fontSize: 23),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          heroSubtitle,
                          style: AppText.body.copyWith(
                            fontSize: 14,
                            color: AppColors.navy.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ElevatedButton(
                              onPressed: primaryIsOngoingReturn
                                  ? () => onOpenPacking(
                                        primary,
                                        mode: PackingMode.pulang,
                                      )
                                  : primaryInPackingStage
                                      ? () => onOpenPacking(
                                            primary,
                                            mode: PackingMode.berangkat,
                                          )
                                      : () => onOpenDetail(primary.id),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.navy,
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                shape: const StadiumBorder(),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    primaryIsOngoingReturn
                                        ? 'Kemas pulang'
                                        : primary.totalBarang == 0
                                            ? 'Tambah barang'
                                            : primaryInPackingStage
                                                ? 'Lanjut mengemas'
                                                : 'Lihat barang',
                                    style: AppText.label.copyWith(fontSize: 13.5),
                                  ),
                                  if (primary.totalBarang > 0) ...[
                                    const SizedBox(width: 4),
                                    const Icon(LucideIcons.chevronRight, size: 16),
                                  ],
                                ],
                              ),
                            ),
                            AvatarStack(
                              names: primary.anggota.map((e) => e.namaTampil).toList(),
                              size: 28,
                              borderColor: AppColors.amber,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  ProgressRing(
                    value: heroRingValue,
                    label: heroRingLabel,
                    sublabel: heroRingSublabel,
                    size: 96,
                    trackColor: AppColors.amberPale,
                    progressColor: AppColors.navy,
                    textColor: AppColors.navy,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Baris grup yang menunjukkan barang belum ada pembawanya
          InkWell(
            onTap: () => onOpenDetail(primary.id),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.blueLight),
              ),
              child: Row(
                children: [
                  AvatarStack(
                    names: primary.anggota.map((e) => e.namaTampil).toList(),
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Grup ${primary.judul}', style: AppText.label),
                        Text(
                          primary.jumlahBelumDibawa == 0
                              ? 'Semua barang sudah ada pembawanya'
                              : '${primary.jumlahBelumDibawa} barang belum ada yang bawa',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ] else ...[
          // Semua perjalanan aktif sudah selesai mengemas
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.blueLight,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: const Row(
              children: [
                BakoMascot(size: 62, mood: BakoMood.happy),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Semua tas sudah siap!', style: AppText.title),
                      SizedBox(height: 4),
                      Text(
                        'Tidak ada perjalanan yang belum selesai dikemas. Kamu bisa arsipkan daftar lama jadi template.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const Text('Mau ngapain hari ini?', style: AppText.subtitle),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ShortcutCard(
                color: AppColors.amberPale,
                icon: LucideIcons.plus,
                label: 'Buat daftar',
                onTap: onCreate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ShortcutCard(
                color: AppColors.blueLight,
                icon: LucideIcons.layers,
                label: 'Template',
                onTap: onOpenTemplates,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Kartu Tips Bako (putih bersih dengan aksen amber lembut agar tidak tabrakan dengan Template)
        InkWell(
          onTap: onOpenTemplates,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.navy,
                    shape: BoxShape.circle,
                  ),
                  child: const BakoMascot(size: 40, mood: BakoMood.smile),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Tips Bako: simpan daftar jadi template, besok tinggal pakai lagi.',
                    style: AppText.body,
                  ),
                ),
                const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.muted),
              ],
            ),
          ),
        ),
        if (others.isNotEmpty) ...[
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(child: Text('Daftar lain', style: AppText.subtitle)),
              Text('${others.length} daftar', style: AppText.caption),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in others) ...[
            _OtherListTile(
              daftar: item,
              currentUserId: user.id,
              onTap: () => onOpenDetail(item.id),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: AppColors.navy),
            ),
            const SizedBox(height: 10),
            Text(label, style: AppText.label),
          ],
        ),
      ),
    );
  }
}

class _OtherListTile extends StatelessWidget {
  const _OtherListTile({
    required this.daftar,
    required this.currentUserId,
    required this.onTap,
  });

  final DaftarBawaan daftar;
  final int currentUserId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final me = daftar.anggotaUntukUser(currentUserId);
    final isOwn = me?.isPemilik ?? false;
    final pemilik = daftar.pemilik?.namaTampil ?? 'Teman';
    final myCount = daftar.jumlahDibawaToken(me?.tokenAkses);

    final isFinished = daftar.diarsipkan || daftar.semuaDikemasPulang;
    final isReadyReturn = !isFinished && daftar.semuaDikemas;

    final Color badgeBg = isFinished
        ? AppColors.navy
        : isReadyReturn
            ? AppColors.amberPale
            : isOwn
                ? AppColors.bluePale
                : AppColors.blueLight;

    final Color badgeFg = isFinished
        ? Colors.white
        : isOwn && !isReadyReturn
            ? AppColors.muted
            : AppColors.navy;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
        ),
        child: Row(
          children: [
            daftar.fotoPerjalanan != null
                ? ItemThumb(foto: daftar.fotoPerjalanan, size: 36, radius: 10)
                : isOwn
                    ? Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: AppColors.bluePale,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.backpack, size: 17, color: AppColors.navy),
                      )
                    : MemberAvatar(name: pemilik, size: 36, backgroundColor: AppColors.amberPale),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    daftar.judul,
                    style: AppText.subtitle.copyWith(fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    isOwn
                        ? '${daftar.totalBarang} barang · ${daftar.jumlahAnggota == 1 ? 'cuma kamu' : '${daftar.jumlahAnggota} orang'}'
                        : 'dari $pemilik · ${daftar.totalBarang} barang',
                    style: AppText.caption.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(99),
                border: isReadyReturn
                    ? Border.all(color: AppColors.amber.withValues(alpha: 0.55), width: 0.9)
                    : null,
              ),
              child: Text(
                daftar.diarsipkan
                    ? 'Arsip'
                    : daftar.semuaDikemasPulang
                        ? 'Selesai'
                        : daftar.semuaDikemas
                            ? 'Siap pulang'
                            : isOwn
                                ? 'Pribadi'
                                : 'Bawa $myCount',
                style: AppText.caption.copyWith(
                  fontSize: 11,
                  height: 1.2,
                  color: badgeFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
