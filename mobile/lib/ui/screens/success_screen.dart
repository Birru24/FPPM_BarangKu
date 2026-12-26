import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';
import '../widgets/bako_mascot.dart';
import '../widgets/common_widgets.dart';

/// Layar 12: Tas sudah siap (sesuai Gambar 15 & Figma 14 Tas siap).
class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key, required this.daftar});

  final DaftarBawaan daftar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.amberPale,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 184,
                height: 184,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.navy, width: 10),
                ),
                child: const BakoMascot(size: 132, mood: BakoMood.happy),
              ),
              const SizedBox(height: 28),
              const Text('Tas sudah siap!', style: AppText.display),
              const SizedBox(height: 10),
              Text(
                '${daftar.totalBarang} barang aman di tas.\nSelamat jalan untuk ${daftar.judul}, hati-hati di jalan!',
                textAlign: TextAlign.center,
                style: AppText.body,
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SummaryChip('${daftar.totalBarang} barang'),
                  const SizedBox(width: 10),
                  _SummaryChip('${daftar.jumlahAnggota} orang'),
                ],
              ),
              const Spacer(),
              PrimaryButton(
                label: 'Kembali ke beranda',
                onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'Lihat daftar',
                backgroundColor: AppColors.amber,
                foregroundColor: AppColors.navy,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(text, style: AppText.label),
    );
  }
}
