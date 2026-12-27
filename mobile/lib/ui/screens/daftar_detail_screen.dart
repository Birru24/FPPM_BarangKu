import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../sheets/item_sheet.dart';
import '../sheets/share_sheet.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'daftar_form_screen.dart';
import 'packing_screen.dart';

/// Layar 6: Detail daftar (sesuai Gambar 9 & Figma 08 Detail daftar).
/// Mendukung polling otomatis setiap 5 detik dan pull-to-refresh sesuai rancangan.
class DaftarDetailScreen extends StatefulWidget {
  const DaftarDetailScreen({
    super.key,
    required this.daftarId,
    this.openAddItemOnLoad = false,
  });

  final int daftarId;
  final bool openAddItemOnLoad;

  @override
  State<DaftarDetailScreen> createState() => _DaftarDetailScreenState();
}

class _DaftarDetailScreenState extends State<DaftarDetailScreen> {
  final _searchCtrl = TextEditingController();
  DaftarBawaan? _daftar;
  Anggota? _me;
  bool _loading = true;
  bool _didAutoOpenSheet = false;
  String? _error;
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
    _searchCtrl.dispose();
    super.dispose();
  }

  String? get _token => context.read<SessionController>().tokenForDaftar(widget.daftarId);

  Future<void> _load({bool silent = false}) async {
    final token = _token;
    if (token == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Token akses tidak ditemukan.';
        });
      }
      return;
    }
    try {
      final res = await context.read<SessionController>().api.getDaftarDetail(token, widget.daftarId);
      if (!mounted) return;
      setState(() {
        _daftar = res.daftar;
        _me = res.me;
        _loading = false;
        _error = null;
      });
      if (widget.openAddItemOnLoad && !_didAutoOpenSheet) {
        _didAutoOpenSheet = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openItemSheet();
        });
      }
    } catch (e) {
      if (!silent && mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _toggleBawa(Barang barang) async {
    final token = _token;
    if (token == null) return;
    try {
      await context.read<SessionController>().api.toggleBawa(token, barang.id);
      await _load(silent: true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _openItemSheet([Barang? existing]) async {
    final d = _daftar;
    final token = _token;
    if (d == null || token == null) return;
    final changed = await showItemSheet(
      context,
      daftarId: d.id,
      daftarJudul: d.judul,
      authToken: token,
      existing: existing,
    );
    if (changed == true && mounted) {
      await _load(silent: true);
    }
  }

  Future<void> _openShare() async {
    final d = _daftar;
    if (d == null) return;
    final updated = await showShareSheet(
      context,
      daftar: d,
      isOwner: _me?.isPemilik ?? false,
    );
    if (updated != null && mounted) {
      setState(() => _daftar = updated);
    }
  }

  Future<void> _editDaftar() async {
    final d = _daftar;
    if (d == null) return;
    final updated = await Navigator.push<DaftarBawaan>(
      context,
      MaterialPageRoute(builder: (_) => DaftarFormScreen(existing: d)),
    );
    if (updated != null && mounted) {
      setState(() => _daftar = updated);
    }
  }

  Future<void> _toggleArchive() async {
    final d = _daftar;
    final token = context.read<SessionController>().token;
    if (d == null || token == null) return;
    final nextVal = !d.diarsipkan;
    try {
      await context.read<SessionController>().api.setArsipDaftar(
            token,
            d.id,
            diarsipkan: nextVal,
          );
      if (!mounted) return;
      showSnack(
        context,
        nextVal
            ? '"${d.judul}" diarsipkan dan siap dipakai lagi sebagai template.'
            : '"${d.judul}" dikembalikan ke daftar aktif.',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _addReminder() async {
    final d = _daftar;
    final token = context.read<SessionController>().token;
    if (d == null || token == null) return;
    try {
      await context.read<SessionController>().api.createReminder(
            token,
            daftarId: d.id,
            judul: 'Pengingat: ${d.judul}',
            pesan: 'Cek kembali ${d.totalBarang} barang bawaanmu (${d.jumlahDikemas}/${d.totalBarang} sudah masuk tas).',
          );
      if (mounted) showSnack(context, 'Pengingat ditambahkan ke Notifikasi.');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _deleteDaftar() async {
    final d = _daftar;
    final token = context.read<SessionController>().token;
    if (d == null || token == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus daftar?'),
        content: Text('Daftar "${d.judul}" beserta semua barang dan anggotanya akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      try {
        await context.read<SessionController>().api.deleteDaftar(token, d.id);
        if (mounted) Navigator.pop(context, true);
      } catch (e) {
        if (mounted) showSnack(context, e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _daftar;
    final isOwner = _me?.isPemilik ?? false;
    final query = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: Text(d?.judul ?? 'Detail daftar'),
        actions: [
          if (d != null && isOwner)
            PopupMenuButton<String>(
              icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
              onSelected: (v) {
                if (v == 'edit') _editDaftar();
                if (v == 'archive') _toggleArchive();
                if (v == 'remind') _addReminder();
                if (v == 'delete') _deleteDaftar();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Ubah daftar')),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(d.diarsipkan ? 'Kembalikan ke daftar aktif' : 'Arsipkan jadi template'),
                ),
                const PopupMenuItem(value: 'remind', child: Text('Buat pengingat')),
                const PopupMenuItem(value: 'delete', child: Text('Hapus daftar')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || d == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'Daftar tidak ditemukan', textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          children: [
                            // Hero kartu biru tua (dengan foto perjalanan jika ada)
                            Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: AppColors.navy,
                                borderRadius: BorderRadius.circular(AppRadius.card),
                              ),
                              child: Stack(
                                children: [
                                  if (AppConfig.photoUrl(d.fotoPerjalanan) != null)
                                    Positioned.fill(
                                      child: Image.network(
                                        AppConfig.photoUrl(d.fotoPerjalanan)!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                      ),
                                    ),
                                  if (AppConfig.photoUrl(d.fotoPerjalanan) != null)
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              AppColors.navy.withValues(alpha: 0.45),
                                              AppColors.navy.withValues(alpha: 0.88),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        // Opsi D: Bako 4K di bingkai kiri
                                        Container(
                                          width: 72,
                                          height: 72,
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.10),
                                            borderRadius: BorderRadius.circular(18),
                                          ),
                                          child: BakoMascot(
                                            size: 60,
                                            mood: d.semuaDikemas
                                                ? BakoMood.happy
                                                : BakoMood.smile,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        // Kolom kanan: tanggal + Ajak, avatar + progres, bar progres
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  if (AppFormatters.rentangTanggal(
                                                          d.tanggalBerangkat, d.tanggalPulang) !=
                                                      null)
                                                    Flexible(
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(
                                                            horizontal: 9, vertical: 4),
                                                        decoration: BoxDecoration(
                                                          color: AppColors.amber,
                                                          borderRadius: BorderRadius.circular(99),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            const Icon(LucideIcons.calendar,
                                                                size: 11.5, color: AppColors.navy),
                                                            const SizedBox(width: 4),
                                                            Flexible(
                                                              child: Text(
                                                                AppFormatters.rentangTanggal(
                                                                    d.tanggalBerangkat,
                                                                    d.tanggalPulang)!,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: AppText.caption.copyWith(
                                                                  fontSize: 11.5,
                                                                  color: AppColors.navy,
                                                                  fontWeight: FontWeight.w800,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    )
                                                  else
                                                    Text(
                                                      'Jadwal fleksibel',
                                                      style: AppText.caption.copyWith(
                                                        fontSize: 11.5,
                                                        color: Colors.white.withValues(alpha: 0.8),
                                                      ),
                                                    ),
                                                  const SizedBox(width: 6),
                                                  const Spacer(),
                                                  InkWell(
                                                    onTap: _openShare,
                                                    borderRadius: BorderRadius.circular(99),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(
                                                          horizontal: 10, vertical: 4),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white.withValues(alpha: 0.18),
                                                        borderRadius: BorderRadius.circular(99),
                                                      ),
                                                      child: Text(
                                                        '+ Ajak',
                                                        style: AppText.caption.copyWith(
                                                          fontSize: 11.5,
                                                          color: Colors.white,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),
                                              Row(
                                                children: [
                                                  AvatarStack(
                                                    names: d.anggota
                                                        .map((e) => e.namaTampil)
                                                        .toList(),
                                                    size: 26,
                                                    borderColor: AppColors.navy,
                                                  ),
                                                  const Spacer(),
                                                  Text(
                                                    '${d.jumlahDibawa}/${d.totalBarang} dibawa',
                                                    style: AppText.caption.copyWith(
                                                      fontSize: 12,
                                                      color: AppColors.amber,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(99),
                                                child: LinearProgressIndicator(
                                                  value: d.progresDibawa,
                                                  minHeight: 6,
                                                  backgroundColor:
                                                      Colors.white.withValues(alpha: 0.22),
                                                  valueColor:
                                                      const AlwaysStoppedAnimation(AppColors.amber),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            // Search + tombol + tambah barang
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _searchCtrl,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      prefixIcon: Icon(LucideIcons.search, size: 18),
                                      hintText: 'Cari atau tambah barang...',
                                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                InkWell(
                                  onTap: () => _openItemSheet(),
                                  borderRadius: BorderRadius.circular(99),
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: const BoxDecoration(
                                      color: AppColors.amber,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(LucideIcons.plus,
                                        color: AppColors.navy, size: 22),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            if (d.barang.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.blueLight),
                                ),
                                child: const Column(
                                  children: [
                                    BakoMascot(size: 86, mood: BakoMood.surprised),
                                    SizedBox(height: 10),
                                    Text('Belum ada barang di daftar ini.',
                                        style: AppText.subtitle),
                                    SizedBox(height: 4),
                                    Text('Ketuk tombol + kuning untuk menambahkan barang.',
                                        style: AppText.caption),
                                  ],
                                ),
                              )
                            else
                              for (final entry in d.barangPerKategori.entries) ...[
                                Builder(
                                  builder: (_) {
                                    final items = query.isEmpty
                                        ? entry.value
                                        : entry.value
                                            .where((b) =>
                                                b.nama.toLowerCase().contains(query) ||
                                                (b.keterangan?.toLowerCase().contains(query) ??
                                                    false))
                                            .toList();
                                    if (items.isEmpty) return const SizedBox.shrink();
                                    final carried =
                                        items.where((b) => b.pembawa != null).length;
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(entry.key, style: AppText.subtitle),
                                            ),
                                            Text(
                                              '$carried dari ${items.length}',
                                              style: AppText.caption,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        for (final item in items) ...[
                                          _BarangRowCard(
                                            barang: item,
                                            myToken: _me?.tokenAkses,
                                            onTap: () => _openItemSheet(item),
                                            onToggleBawa: () => _toggleBawa(item),
                                          ),
                                          const SizedBox(height: 8),
                                        ],
                                        const SizedBox(height: 10),
                                      ],
                                    );
                                  },
                                ),
                              ],
                          ],
                        ),
                      ),
                    ),
                    // Bottom bar Bagikan & Mulai mengemas
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                      decoration: BoxDecoration(
                        color: AppColors.cream,
                        border: Border(top: BorderSide(color: AppColors.blueLight)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: OutlinedButton.icon(
                                onPressed: _openShare,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50),
                                  backgroundColor: AppColors.bluePale,
                                  foregroundColor: AppColors.navy,
                                  side: BorderSide.none,
                                  shape: const StadiumBorder(),
                                ),
                                icon: const Icon(LucideIcons.share2, size: 17),
                                label: const Text('Bagikan', style: AppText.label),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 3,
                              child: ElevatedButton.icon(
                                onPressed: d.barang.isEmpty
                                    ? () => _openItemSheet()
                                    : () async {
                                        final mode = d.semuaDikemas
                                            ? PackingMode.pulang
                                            : PackingMode.berangkat;
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => PackingScreen(
                                              daftarId: d.id,
                                              initialMode: mode,
                                            ),
                                          ),
                                        );
                                        if (mounted) _load(silent: true);
                                      },
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50),
                                ),
                                icon: Icon(
                                  d.barang.isEmpty
                                      ? LucideIcons.plus
                                      : d.semuaDikemas
                                          ? LucideIcons.house
                                          : LucideIcons.backpack,
                                  size: 18,
                                ),
                                label: Text(
                                  d.barang.isEmpty
                                      ? 'Tambah barang'
                                      : d.semuaDikemas
                                          ? 'Kemas untuk pulang'
                                          : 'Mulai mengemas',
                                ),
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

class _BarangRowCard extends StatelessWidget {
  const _BarangRowCard({
    required this.barang,
    required this.myToken,
    required this.onTap,
    required this.onToggleBawa,
  });

  final Barang barang;
  final String? myToken;
  final VoidCallback onTap;
  final VoidCallback onToggleBawa;

  @override
  Widget build(BuildContext context) {
    final pembawa = barang.pembawa;
    final isMine = pembawa != null && pembawa.token == myToken;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.blueLight),
        ),
        child: Row(
          children: [
            ItemThumb(foto: barang.foto, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(barang.nama, style: AppText.subtitle),
                  Text(
                    pembawa == null
                        ? '${barang.jumlah} buah · belum ada'
                        : isMine
                            ? '${barang.jumlah} buah · kamu'
                            : '${barang.jumlah} buah · dibawa ${pembawa.nama}',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (pembawa == null)
              OutlinedButton(
                onPressed: onToggleBawa,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: const BorderSide(color: AppColors.blueLight),
                  shape: const StadiumBorder(),
                ),
                child: const Text('+ Bawa', style: AppText.caption),
              )
            else if (isMine)
              InkWell(
                onTap: onToggleBawa,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.amber,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.check, size: 14, color: AppColors.navy),
                      const SizedBox(width: 4),
                      Text(
                        'Aku bawa',
                        style: AppText.caption.copyWith(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              MemberAvatar(name: pembawa.nama, size: 32, backgroundColor: AppColors.bluePale),
          ],
        ),
      ),
    );
  }
}
