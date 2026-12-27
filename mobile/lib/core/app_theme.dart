import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Design system BarangKu sesuai Figma & proposal:
/// latar krem #FFFBF3, navy #002C6E, amber #FCB814, font Nunito, ikon Lucide.
class AppColors {
  AppColors._();

  static const cream = Color(0xFFFFFBF3);
  static const navy = Color(0xFF002C6E);
  static const amber = Color(0xFFFCB814);
  static const amberDeep = Color(0xFFD98A00);
  static const amberPale = Color(0xFFFFF4D6);
  static const blue = Color(0xFF3B82F6);
  static const blueLight = Color(0xFFDBEAFE);
  static const bluePale = Color(0xFFF1F5FD);
  static const muted = Color(0xFF526585);
  static const border = Color(0xFFCBD7EC);
  static const danger = Color(0xFFD94C4C);
  static const dangerPale = Color(0xFFFDE8E8);
  static const white = Colors.white;
}

class AppText {
  AppText._();

  static const _family = 'Nunito';

  static const display = TextStyle(
    fontFamily: _family,
    fontSize: 30,
    height: 1.15,
    fontWeight: FontWeight.w800,
    color: AppColors.navy,
  );

  static const headline = TextStyle(
    fontFamily: _family,
    fontSize: 24,
    height: 1.18,
    fontWeight: FontWeight.w800,
    color: AppColors.navy,
  );

  static const title = TextStyle(
    fontFamily: _family,
    fontSize: 19,
    height: 1.2,
    fontWeight: FontWeight.w800,
    color: AppColors.navy,
  );

  static const subtitle = TextStyle(
    fontFamily: _family,
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
  );

  static const body = TextStyle(
    fontFamily: _family,
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w600,
    color: AppColors.navy,
  );

  static const bodyMuted = TextStyle(
    fontFamily: _family,
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w600,
    color: AppColors.muted,
  );

  static const caption = TextStyle(
    fontFamily: _family,
    fontSize: 12.5,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: AppColors.muted,
  );

  static const label = TextStyle(
    fontFamily: _family,
    fontSize: 14.5,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
  );

  static const button = TextStyle(
    fontFamily: _family,
    fontSize: 16,
    height: 1.2,
    fontWeight: FontWeight.w800,
    color: Colors.white,
  );
}

class AppRadius {
  AppRadius._();

  static const card = 22.0;
  static const sheet = 28.0;
  static const field = 18.0;
  static const pill = 999.0;
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.navy,
      onPrimary: Colors.white,
      secondary: AppColors.amber,
      onSecondary: AppColors.navy,
      surface: Colors.white,
      onSurface: AppColors.navy,
      error: AppColors.danger,
    );

    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Nunito',
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'Nunito',
        bodyColor: AppColors.navy,
        displayColor: AppColors.navy,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.navy,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: AppText.title,
      ),
      iconTheme: const IconThemeData(color: AppColors.navy),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(LucideIcons.arrowLeft, size: 22),
        closeButtonIconBuilder: (_) => const Icon(LucideIcons.x, size: 20),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: AppText.bodyMuted.copyWith(
          color: AppColors.muted.withValues(alpha: 0.65),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.blueLight, width: 1.4),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.blueLight, width: 1.4),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.navy, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
          textStyle: AppText.button,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.navy,
        contentTextStyle: AppText.body.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
