import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../services/session_controller.dart';
import '../sheets/date_range_sheet.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';

/// Layar 5: Daftar baru / Ubah daftar (sesuai Gambar 8 & Figma 07 Daftar baru)
/// dengan pemilih rentang tanggal ala aplikasi booking hotel (Berangkat – Pulang).
class DaftarFormScreen extends StatefulWidget {
  const DaftarFormScreen({super.key, this.existing});

  final DaftarBawaan? existing;

  @override
  State<DaftarFormScreen> createState() => _DaftarFormScreenState();
}

class _DaftarFormScreenState extends State<DaftarFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _judulCtrl;
  late final TextEditingController _ketCtrl;
  DateTime? _berangkat;
  DateTime? _pulang;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _judulCtrl = TextEditingController(text: widget.existing?.judul ?? '');
    _ketCtrl = TextEditingController(text: widget.existing?.keterangan ?? '');
    _berangkat = widget.existing?.tanggalBerangkat;
    _pulang = widget.existing?.tanggalPulang;
  }

  @override
  void dispose() {
    _judulCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  Future<void> _openHotelCalendar() async {
    final result = await showHotelDateRangeSheet(
      context,
      initialBerangkat: _berangkat,
      initialPulang: _pulang,
    );
    if (result != null && mounted) {
      setState(() {
        _berangkat = result.berangkat;
        _pulang = result.pulang;
      });
    }
  }

  String? get _durationLabel {
    if (_berangkat == null || _pulang == null) return null;
    final nights = _pulang!.difference(_berangkat!).inDays;
    if (nights <= 0) return '1 hari';
    return '$nights malam · ${nights + 1} hari';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = context.read<SessionController>();
    if (session.token == null) return;
    setState(() => _saving = true);
    try {
      final DaftarBawaan result;
      if (_isEdit) {
        result = await session.api.updateDaftar(
          session.token!,
          widget.existing!.id,
          judul: _judulCtrl.text.trim(),
          keterangan: _ketCtrl.text.trim(),
          tanggalBerangkat: _berangkat,
          tanggalPulang: _pulang,
          clearTanggalBerangkat: _berangkat == null,
          clearTanggalPulang: _pulang == null,
        );
      } else {
        result = await session.api.createDaftar(
          session.token!,
          judul: _judulCtrl.text.trim(),
          keterangan: _ketCtrl.text.trim().isEmpty ? null : _ketCtrl.text.trim(),
          tanggalBerangkat: _berangkat,
          tanggalPulang: _pulang,
        );
      }
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDate = _berangkat != null || _pulang != null;

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Ubah daftar' : 'Daftar baru')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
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
                                      _isEdit ? 'Perbarui rencana' : 'Mulai dari daftar kosong',
                                      style: AppText.title.copyWith(color: Colors.white),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Tulis sendiri barang yang mau dibawa. Bako tetap ingatkan sebelum berangkat.',
                                      style: AppText.caption.copyWith(
                                        color: Colors.white.withValues(alpha: 0.92),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              const BakoMascot(size: 74, mood: BakoMood.happy),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text('Nama daftar', style: AppText.label),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _judulCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(hintText: 'Contoh: Camping Dieng'),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Nama daftar wajib diisi' : null,
                        ),
                        const SizedBox(height: 16),
                        const Text('Keterangan (opsional)', style: AppText.label),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _ketCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: 'Contoh: bawa peralatan liburan paling efisien',
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Tanggal berangkat & pulang (opsional)',
                                  style: AppText.label),
                            ),
                            if (hasDate)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _berangkat = null;
                                  _pulang = null;
                                }),
                                child: Text(
                                  'Hapus',
                                  style: AppText.caption.copyWith(
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Kartu pemilih tanggal ala booking hotel (Berangkat -> Pulang)
                        InkWell(
                          onTap: _openHotelCalendar,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: hasDate ? AppColors.navy : AppColors.blueLight,
                                width: hasDate ? 1.5 : 1.3,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _TripDateColumn(
                                        icon: LucideIcons.calendarArrowUp,
                                        label: 'Berangkat',
                                        value: _berangkat == null
                                            ? 'Pilih tanggal'
                                            : AppFormatters.tanggalPendek(_berangkat!),
                                        filled: _berangkat != null,
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 10),
                                      width: 30,
                                      height: 30,
                                      decoration: const BoxDecoration(
                                        color: AppColors.bluePale,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        LucideIcons.arrowRight,
                                        size: 16,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                    Expanded(
                                      child: _TripDateColumn(
                                        icon: LucideIcons.calendarArrowDown,
                                        label: 'Pulang',
                                        value: _pulang == null
                                            ? 'Pilih tanggal'
                                            : AppFormatters.tanggalPendek(_pulang!),
                                        filled: _pulang != null,
                                      ),
                                    ),
                                  ],
                                ),
                                if (_durationLabel != null) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.amberPale,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(LucideIcons.moon,
                                            size: 14, color: AppColors.navy),
                                        const SizedBox(width: 6),
                                        Text(
                                          _durationLabel!,
                                          style: AppText.caption.copyWith(
                                            color: AppColors.navy,
                                            fontWeight: FontWeight.w800,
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
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: _isEdit ? 'Simpan perubahan' : 'Buat daftar',
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TripDateColumn extends StatelessWidget {
  const _TripDateColumn({
    required this.icon,
    required this.label,
    required this.value,
    required this.filled,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.muted),
            const SizedBox(width: 5),
            Text(label, style: AppText.caption),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppText.subtitle.copyWith(
            fontSize: 15,
            color: filled ? AppColors.navy : AppColors.muted.withValues(alpha: 0.7),
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
