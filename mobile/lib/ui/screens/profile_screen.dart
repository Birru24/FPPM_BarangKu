import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';

/// Layar 13: Profil (sesuai Gambar 16 & Figma 15 Profil).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _picker = ImagePicker();
  bool _uploadingPhoto = false;

  Future<void> _pickProfilePhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 480,
        imageQuality: 75,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _uploadingPhoto = true);
      await context.read<SessionController>().uploadProfilePhoto(
            photoBytes: bytes,
            photoFilename: picked.name,
          );
      if (mounted) showSnack(context, 'Foto profil berhasil diperbarui!');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _deleteProfilePhoto() async {
    setState(() => _uploadingPhoto = true);
    try {
      await context.read<SessionController>().deleteProfilePhoto();
      if (mounted) showSnack(context, 'Foto profil dihapus.');
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  void _chooseProfilePhoto() {
    final hasPhoto = context.read<SessionController>().currentUser?.fotoProfil != null;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(LucideIcons.camera, color: AppColors.navy),
                title: const Text('Ambil foto (Kamera)', style: AppText.subtitle),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickProfilePhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.image, color: AppColors.navy),
                title: const Text('Pilih dari galeri', style: AppText.subtitle),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickProfilePhoto(ImageSource.gallery);
                },
              ),
              if (hasPhoto)
                ListTile(
                  leading: const Icon(LucideIcons.trash2, color: AppColors.danger),
                  title: Text('Hapus foto profil',
                      style: AppText.subtitle.copyWith(color: AppColors.danger)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _deleteProfilePhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    final session = context.read<SessionController>();
    final user = session.currentUser;
    if (user == null) return;

    final namaCtrl = TextEditingController(text: user.nama);
    final emailCtrl = TextEditingController(text: user.email);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: namaCtrl,
              decoration: const InputDecoration(labelText: 'Nama panggilan'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && mounted) {
      try {
        await session.updateProfile(
          nama: namaCtrl.text.trim(),
          email: emailCtrl.text.trim(),
        );
        if (mounted) showSnack(context, 'Profil berhasil diperbarui.');
      } catch (e) {
        if (mounted) showSnack(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti kata sandi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kata sandi lama'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kata sandi baru (min. 8 karakter)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (ok == true && mounted) {
      try {
        await context.read<SessionController>().changePassword(
              oldPassword: oldCtrl.text,
              newPassword: newCtrl.text,
            );
        if (mounted) showSnack(context, 'Kata sandi berhasil diubah.');
      } catch (e) {
        if (mounted) showSnack(context, e.toString(), isError: true);
      }
    }
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tentang BarangKu'),
        content: Text(
          'BarangKu: Daftar Barang Bersama\n'
          'Versi 1.0 (Debug Mode)\n\n'
          'Proyek Akhir Pemrograman Mobile — Kelompok -0.2\n'
          'Backend API: ${AppConfig.normalizedBase}\n'
          'Database: SQL Server (BarangKuDB)',
          style: AppText.bodyMuted,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    await context.read<SessionController>().logout();
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final user = session.currentUser;
    final stats = session.stats;

    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          // Kartu profil
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.blueLight),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _uploadingPhoto ? null : _chooseProfilePhoto,
                  child: Stack(
                    children: [
                      MemberAvatar(
                        name: user.nama,
                        size: 58,
                        backgroundColor: AppColors.amber,
                        photo: user.fotoProfil,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: AppColors.navy,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: _uploadingPhoto
                              ? const Padding(
                                  padding: EdgeInsets.all(3),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(LucideIcons.camera, size: 11, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.nama, style: AppText.title),
                      Text(user.email, style: AppText.caption),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _editProfile,
                  style: IconButton.styleFrom(backgroundColor: AppColors.bluePale),
                  icon: const Icon(LucideIcons.pencil, size: 18, color: AppColors.navy),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 3 Angka ringkasan
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.blueLight),
            ),
            child: Row(
              children: [
                _StatCol(value: '${stats.daftarKamu}', label: 'Daftar kamu'),
                _StatCol(value: '${stats.diajakTeman}', label: 'Diajak teman'),
                _StatCol(value: '${stats.kamuBawa}', label: 'Kamu bawa'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('Akun', style: AppText.label),
          const SizedBox(height: 8),
          _MenuCard(
            children: [
              _MenuRow(
                icon: LucideIcons.user,
                title: 'Nama panggilan',
                trailing: user.nama,
                onTap: _editProfile,
              ),
              const Divider(height: 1),
              _MenuRow(
                icon: LucideIcons.mail,
                title: 'Email',
                trailing: user.email,
                onTap: _editProfile,
              ),
              const Divider(height: 1),
              _MenuRow(
                icon: LucideIcons.lock,
                title: 'Kata sandi',
                trailing: 'Ubah',
                onTap: _changePassword,
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Lainnya', style: AppText.label),
          const SizedBox(height: 8),
          _MenuCard(
            children: [
              _MenuRow(
                icon: LucideIcons.info,
                title: 'Tentang BarangKu',
                trailing: 'Versi 1.0',
                onTap: _showAbout,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.blueLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                BakoMascot(size: 52, mood: BakoMood.happy),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Bako selalu siap bantu pastikan barang bawaanmu aman berangkat & pulang!',
                    style: AppText.body,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _logout,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: AppColors.navy,
              side: const BorderSide(color: AppColors.blueLight, width: 1.5),
              shape: const StadiumBorder(),
              backgroundColor: Colors.white,
            ),
            icon: const Icon(LucideIcons.logOut, size: 18),
            label: const Text('Keluar', style: AppText.label),
          ),
        ],
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  const _StatCol({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: AppText.headline),
          const SizedBox(height: 2),
          Text(label, style: AppText.caption),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.blueLight),
      ),
      child: Column(children: children),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AppColors.amberPale,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 17, color: AppColors.navy),
      ),
      title: Text(title, style: AppText.body),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              trailing,
              style: AppText.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.muted),
        ],
      ),
    );
  }
}
