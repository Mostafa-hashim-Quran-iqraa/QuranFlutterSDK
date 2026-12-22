import 'package:flutter/widgets.dart';

/// App strings (Arabic + English), following the app locale.
class AppStrings {
  const AppStrings._(this.isArabic);

  final bool isArabic;

  static AppStrings of(BuildContext context) =>
      AppStrings._(Localizations.localeOf(context).languageCode == 'ar');

  String _t(String en, String ar) => isArabic ? ar : en;

  String get appName => 'QuranSDK';
  String get quran => _t('Quran', 'المصحف');
  String get openQuranPage => _t('Open Quran Page', 'فتح صفحة المصحف');
  String get pageBackgroundColor => _t('Page Background color', 'لون خلفية الصفحة');
  String get fontColor => _t('Font Color', 'لون الخط');
  String get suraHeaderColor => _t('Sura Header Color', 'لون برواز السورة');
  String get suraTitleColor => _t('Sura Title Color', 'لون اسم السورة');
  String get highlightColor => _t('Highlight Color', 'لون تحديد الآيات');
  String get highlightWordOrAya => _t('Highlight word or aya', 'التحديد بالكلمة أو بالآية');
  String get highlightAya => _t('Highlight Aya', 'التحديد بالآية');
  String get highlightWord => _t('Highlight Word', 'التحديد بالكلمة');
  String get clickOnJuzAndSuraNames =>
      _t('Click on Juz and Sura Names', 'الضغط على اسم الجزء والسورة');
  String get juzClickable => _t('Juz Clickable', 'الجزء قابل للنقر');
  String get suraClickable => _t('Sura Clickable', 'السورة قابلة للنقر');
  String get fontWeight => _t('Font Weight', 'سمك الخط');
  String get bold => _t('Bold', 'سميك');
  String get regular => _t('Regular', 'عادي');
  String get pageNumber => _t('Page Number', 'رقم الصفحة');
  String get ayaNumberColor => _t('Aya Number Color', 'لون أرقام الآيات');
  String get quranPagesVersion => _t('Quran Print version', 'نسخة طبعة المصحف');
  String get kingFahd1441 => 'King Fahd 1441';
  String get kingFahd1441Colored => _t('King Fahd 1441 colored', 'الملك فهد 1441 ملون');
  String get bookmarkHighlightColor =>
      _t('Bookmark Highlight Color', 'لون تحديد مرجعيات الآيات');
  String get errorHighlightColor =>
      _t('Error Word Color', 'لون الكلمة التى بها خطأ تحفيظ');
  String get display => _t('Display', 'العرض');
  String get fontSize => _t('Font size', 'حجم الخط');
  String get quarterToast => _t('Hizb and quarter message', 'تنبيه الحزب والربع');
  String get juzAndSuraNames => _t('Juz and sura names', 'اسم الجزء والسورة فوق الصفحة');
  String get bookmarks => _t('Bookmarks', 'المرجعيات');
  String get openQuranIndex => _t('Open Quran Index', 'فتح فهرس المصحف');
}
