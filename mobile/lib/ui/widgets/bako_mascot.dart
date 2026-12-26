import 'package:flutter/material.dart';

enum BakoMood { happy, surprised, smile }

/// Maskot Bako menggunakan aset 4K PNG dari folder `Maskot aplikasi`.
class BakoMascot extends StatelessWidget {
  const BakoMascot({
    super.key,
    this.size = 96,
    this.mood = BakoMood.happy,
  });

  final double size;
  final BakoMood mood;

  String get _assetPath {
    switch (mood) {
      case BakoMood.happy:
        return 'assets/mascot/1_happy_4k.png';
      case BakoMood.surprised:
        return 'assets/mascot/2_surprised_4k.png';
      case BakoMood.smile:
        return 'assets/mascot/3_smile_4k.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      _assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}
