import 'package:flutter/widgets.dart';

import '../models/quran_models.dart';

/// The few user-facing strings of the SDK, in English and Arabic.
/// The language follows the app locale (`Localizations.localeOf`).
class QuranLibStrings {
  const QuranLibStrings._(this._ar);

  final bool _ar;

  static QuranLibStrings of(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode;
    return QuranLibStrings._(code == 'ar');
  }

  String get downloadingQuranData =>
      _ar ? 'جاري تنزيل ملفات المصحف…' : 'Downloading Quran Data…';
  String get downloadingQuranFonts =>
      _ar ? 'جاري تنزيل خطوط المصحف…' : 'Downloading Quran Fonts…';
  String get errorWhileDownloadingFiles =>
      _ar ? 'حدث خطأ أثناء تنزيل الملفات!' : 'Error while downloading files!';
  String get holyQuran => _ar ? 'القرآن الكريم' : 'Holy Quran';
  String get downloadingFailed => _ar ? 'فشل التنزيل' : 'Downloading Failed';
  String get preparingQuranFiles =>
      _ar ? 'جاري إعداد ملفات المصحف…' : 'Preparing quran files…';
  String get versionNotAvailable =>
      _ar ? 'هذا المصحف غير متاح على الخادم بعد' : 'This Mushaf is not on the server yet';
  String get tryAgain => _ar ? 'إعادة المحاولة' : 'Try Again';
  String get error => _ar ? 'خطأ' : 'Error';
  String get errorLoadingQuran =>
      _ar ? 'تعذر تحميل صفحات المصحف' : 'Could not load the Quran pages';
  String get copy => _ar ? 'نسخ' : 'Copy';
  String get share => _ar ? 'مشاركة' : 'Share';

  /// `الحزب 2`, `ربع الحزب 2`, `نصف الحزب 2` or `ثلاثة أرباع الحزب 2`.
  String quarterName(QuarterIndexItem quarter) {
    final number = quarter.hizbId;
    final ar = 'الحزب $number';
    return switch (quarter.numberInHizb) {
      1 => _ar ? ar : 'Hizb $number',
      2 => _ar ? 'ربع $ar' : 'Quarter of hizb $number',
      3 => _ar ? 'نصف $ar' : 'Half of hizb $number',
      _ => _ar ? 'ثلاثة أرباع $ar' : 'Three quarters of hizb $number',
    };
  }
}
