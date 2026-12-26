import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../widgets/common_widgets.dart';

/// Layar 7: Sheet Tambah / Ubah barang (memakai kamera / galeri).
Future<bool?> showItemSheet(
  BuildContext context, {
  required int daftarId,
  required String daftarJudul,
  required String authToken,
  Barang? existing,
  bool dariModePulang = false,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
    ),
    builder: (_) => _ItemSheetBody(
      daftarId: daftarId,
      daftarJudul: daftarJudul,
      authToken: authToken,
      existing: existing,
      dariModePulang: dariModePulang,
    ),
  );
}

class _ItemSheetBody extends StatefulWidget {
  const _ItemSheetBody({
    required this.daftarId,
    required this.daftarJudul,
    required this.authToken,
    this.existing,
    this.dariModePulang = false,
  });

  final int daftarId;
  final String daftarJudul;
  final String authToken;
  final Barang? existing;
  final bool dariModePulang;

  @override
  State<_ItemSheetBody> createState() => _ItemSheetBodyState();
}

class _ItemSheetBodyState extends State<_ItemSheetBody> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaCtrl;
  late final TextEditingController _ketCtrl;
  late int _jumlah;
  late String _kategori;
  Uint8List? _photoBytes;
  String? _photoFilename;
  bool _hapusFoto = false;
  bool _saving = false;

  final _picker = ImagePicker();

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _namaCtrl = TextEditingController(text: widget.existing?.nama ?? '');
    _ketCtrl = TextEditingController(text: widget.existing?.keterangan ?? '');
    _jumlah = widget.existing?.jumlah ?? 1;
    _kategori = widget.existing?.kategori ?? Kategori.perlengkapan;
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      // Sesuai proposal Tabel 4: lebar ~480px, kualitas 70%
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 480,
        imageQuality: 70,
      );
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _photoBytes = bytes;
          _photoFilename = picked.name;
          _hapusFoto = false;
        });
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Gagal mengambil foto: $e', isError: true);
    }
  }

  void _choosePhotoSource() {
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
                  _pickPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.image, color: AppColors.navy),
                title: const Text('Pilih dari galeri', style: AppText.subtitle),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.gallery);
                },
              ),
              if (_photoBytes != null || (!_hapusFoto && widget.existing?.foto != null))
                ListTile(
                  leading: const Icon(LucideIcons.trash2, color: AppColors.danger),
                  title: Text('Hapus foto', style: AppText.subtitle.copyWith(color: AppColors.danger)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _photoBytes = null;
                      _photoFilename = null;
                      _hapusFoto = true;
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final api = context.read<SessionController>().api;
      if (_isEdit) {
        await api.updateBarang(
          widget.authToken,
          widget.existing!.id,
          nama: _namaCtrl.text.trim(),
          jumlah: _jumlah,
          kategori: _kategori,
          keterangan: _ketCtrl.text.trim(),
          photoBytes: _photoBytes,
          photoFilename: _photoFilename,
          hapusFoto: _hapusFoto,
        );
      } else {
        await api.addBarang(
          widget.authToken,
          widget.daftarId,
          nama: _namaCtrl.text.trim(),
          jumlah: _jumlah,
          kategori: _kategori,
          keterangan: _ketCtrl.text.trim(),
          photoBytes: _photoBytes,
          photoFilename: _photoFilename,
          dariModePulang: widget.dariModePulang,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (!_isEdit) return;
    setState(() => _saving = true);
    try {
      final api = context.read<SessionController>().api;
      await api.deleteBarang(widget.authToken, widget.existing!.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingUrl = !_hapusFoto ? AppConfig.photoUrl(widget.existing?.foto) : null;
    final hasPhoto = _photoBytes != null || existingUrl != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.bluePale,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(LucideIcons.packagePlus, color: AppColors.navy, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEdit
                              ? 'Ubah barang'
                              : widget.dariModePulang
                                  ? 'Tambah barang baru'
                                  : 'Tambah barang',
                          style: AppText.title,
                        ),
                        Text(
                          widget.dariModePulang
                              ? 'Untuk dibawa pulang · ${widget.daftarJudul}'
                              : 'ke ${widget.daftarJudul}',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Kotak Foto barang (sesuai Gambar 10)
              InkWell(
                onTap: _choosePhotoSource,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.blueLight, width: 1.4),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 56,
                          height: 56,
                          color: AppColors.bluePale,
                          child: _photoBytes != null
                              ? Image.memory(_photoBytes!, fit: BoxFit.cover)
                              : existingUrl != null
                                  ? Image.network(existingUrl, fit: BoxFit.cover)
                                  : const Icon(LucideIcons.camera, color: AppColors.navy),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Foto barang', style: AppText.label),
                            const SizedBox(height: 2),
                            Text(
                              hasPhoto
                                  ? 'Foto terpasang. Ketuk untuk mengganti.'
                                  : 'Opsional. Ketuk untuk ambil atau pilih.',
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Nama barang', style: AppText.label),
              const SizedBox(height: 6),
              TextFormField(
                controller: _namaCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: 'Contoh: Senter'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama barang wajib diisi' : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text('Jumlah', style: AppText.label),
                  const Spacer(),
                  _StepperBtn(
                    icon: LucideIcons.minus,
                    color: AppColors.bluePale,
                    iconColor: AppColors.navy,
                    onTap: _jumlah > 1 ? () => setState(() => _jumlah--) : null,
                  ),
                  SizedBox(
                    width: 44,
                    child: Center(
                      child: Text('$_jumlah', style: AppText.title),
                    ),
                  ),
                  _StepperBtn(
                    icon: LucideIcons.plus,
                    color: AppColors.amber,
                    iconColor: AppColors.navy,
                    onTap: () => setState(() => _jumlah++),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Kategori', style: AppText.label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: Kategori.semua.map((kat) {
                  final active = _kategori == kat;
                  return ChoiceChip(
                    label: Text(kat),
                    selected: active,
                    showCheckmark: true,
                    checkmarkColor: Colors.white,
                    selectedColor: AppColors.navy,
                    backgroundColor: AppColors.bluePale,
                    labelStyle: AppText.body.copyWith(
                      fontSize: 13.5,
                      color: active ? Colors.white : AppColors.navy,
                    ),
                    shape: const StadiumBorder(side: BorderSide.none),
                    onSelected: (_) => setState(() => _kategori = kat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text('Keterangan (opsional)', style: AppText.label),
              const SizedBox(height: 6),
              TextFormField(
                controller: _ketCtrl,
                decoration: const InputDecoration(hintText: 'Contoh: pakai baterai AA'),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: _isEdit ? 'Simpan perubahan' : 'Tambah ke daftar',
                loading: _saving,
                onPressed: _save,
              ),
              if (_isEdit) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(LucideIcons.trash2, size: 18, color: AppColors.danger),
                    label: Text(
                      'Hapus barang',
                      style: AppText.label.copyWith(color: AppColors.danger),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperBtn extends StatelessWidget {
  const _StepperBtn({
    required this.icon,
    required this.color,
    required this.iconColor,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: onTap == null ? color.withValues(alpha: 0.4) : color,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: iconColor),
      ),
    );
  }
}
