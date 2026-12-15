import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const colorPrimary = Color(0xFF0073C9);
  static const colorPrimaryDark = Color(0xFF001E35);
  static const white = Color(0xFFFFFFFF);
  static const whiteSmoke = Color(0xFFFCFCF8);
  static const krema = Color(0xFFFDF8F2);
  static const brown = Color(0xFFE7A870);
  static const gray100 = Color(0xFFF1F5F9);
  static const gray200 = Color(0xFFE2E8F0);
  static const gray400 = Color(0xFF94A3B8);
  static const divider = Color(0xFFEEEEEE);
  static const deleteRed = Color(0xFFE57373);
  static const errorRed = Color(0xFFE53935);
}

const appFontFamily = 'NotoSansArabic';

ThemeData buildAppTheme() => ThemeData(
      useMaterial3: true,
      fontFamily: appFontFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.colorPrimary,
        primary: AppColors.colorPrimary,
        surface: AppColors.white,
      ),
      scaffoldBackgroundColor: AppColors.white,
    );
