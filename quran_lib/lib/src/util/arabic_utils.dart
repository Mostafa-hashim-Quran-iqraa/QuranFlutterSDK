const _arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// `12` → `١٢`.
String toArabicNumber(int number) =>
    number.toString().split('').map((d) => _arabicDigits[int.parse(d)]).join();

/// True for Arabic tashkeel / Quranic annotation marks (harakat, sukun,
/// superscript alef, Uthmani recitation signs) plus tatweel (kashida).
bool isTashkeel(int c) =>
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == 0x0670 ||
    c == 0x0640 || // tatweel
    (c >= 0x06D6 && c <= 0x06ED) ||
    (c >= 0x08D4 && c <= 0x08FF);

final _whitespace = RegExp(r'\s');

/// Removes tashkeel/tatweel and collapses whitespace runs into one space.
String stripTashkeel(String input) {
  final sb = StringBuffer();
  var lastWasSpace = false;
  for (final rune in input.runes) {
    if (isTashkeel(rune)) continue;
    final ch = String.fromCharCode(rune);
    if (_whitespace.hasMatch(ch)) {
      if (!lastWasSpace) sb.write(' ');
      lastWasSpace = true;
    } else {
      sb.write(ch);
      lastWasSpace = false;
    }
  }
  return sb.toString().trim();
}

/// Normalises a search query: the Mushaf "copy" action appends a citation
/// line (`...\nسورة الفاتحة - آية 6`), so everything from the first newline
/// is dropped, then tashkeel is stripped, and the aya's number the copied text
/// may end with.
String normalizeSearchQuery(String query) {
  final firstLine = query.split('\n').first;
  return stripTashkeel(firstLine.trim()).replaceFirst(_trailingNumber, '');
}

/// Digits (Western, Arabic-Indic and Persian) and spaces at the end.
final _trailingNumber = RegExp(r'[\s0-9\u0660-\u0669\u06F0-\u06F9]+$');
