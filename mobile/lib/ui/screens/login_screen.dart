import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../services/session_controller.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';
import 'invite_join_screen.dart';
import 'register_screen.dart';

/// Layar 1: Masuk (sesuai Gambar 4 & Figma 03 Masuk).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.onLoggedIn});

  final VoidCallback? onLoggedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _fillDemo() {
    _emailCtrl.text = 'angkasa@email.com';
    _passCtrl.text = 'barangku123';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final session = context.read<SessionController>();
    try {
      await session.login(_emailCtrl.text.trim(), _passCtrl.text);
      if (!mounted) return;
      widget.onLoggedIn?.call();
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _openServerDialog() async {
    final ctrl = TextEditingController(text: AppConfig.normalizedBase);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Alamat Server API'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Otomatis mencoba 127.0.0.1 (USB), IP Wi-Fi laptop, dan 10.0.2.2 (Emulator). '
              'Isi manual jika laptop pindah Wi-Fi:',
              style: AppText.caption,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'http://192.168.1.28:3000'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Reset otomatis'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved != null && mounted) {
      await AppConfig.saveCustomUrl(saved.isEmpty ? null : saved);
      if (mounted) {
        showSnack(context, 'Server aktif: ${AppConfig.normalizedBase}');
      }
    }
  }

  Future<void> _openCodeDialog() async {
    final ctrl = TextEditingController();
    final kode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka undangan teman'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Contoh: x7k2p'),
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
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InviteJoinScreen(kode: kode)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<SessionController>().loading;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kartu sambutan biru "Halo lagi!" + Bako
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 22, 16, 22),
                  decoration: BoxDecoration(
                    color: AppColors.blue,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Halo lagi!',
                              style: AppText.display.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Daftar barangmu sudah menunggu.',
                              style: AppText.body.copyWith(
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const BakoMascot(size: 86, mood: BakoMood.happy),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Masuk ke BarangKu', style: AppText.headline),
                    ),
                    IconButton(
                      tooltip: 'Atur server API',
                      onPressed: _openServerDialog,
                      icon: const Icon(LucideIcons.server, size: 19, color: AppColors.muted),
                    ),
                    TextButton(
                      onPressed: _fillDemo,
                      child: const Text('Isi demo'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Email', style: AppText.label),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.mail, size: 19),
                    hintText: 'angkasa@email.com',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
                    if (!v.contains('@')) return 'Format email tidak valid';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                const Text('Kata sandi', style: AppText.label),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(LucideIcons.lock, size: 19),
                    hintText: 'Minimal 8 karakter',
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 19,
                      ),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Kata sandi wajib diisi' : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => showSnack(
                      context,
                      'Hubungi admin/pemilik server lokal atau daftar akun baru.',
                    ),
                    child: const Text('Lupa kata sandi?'),
                  ),
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: 'Masuk',
                  loading: loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Belum punya akun?', style: AppText.bodyMuted),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      ),
                      child: const Text('Daftar'),
                    ),
                  ],
                ),
                Center(
                  child: TextButton.icon(
                    onPressed: _openCodeDialog,
                    icon: const Icon(LucideIcons.link2, size: 16),
                    label: const Text('Punya kode undangan? Masuk sebagai tamu'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
