import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Ayas to highlight together, from the first to the last and over any pages
/// between them, such as a daily portion. The numbers are those of the Mushaf
/// on the screen: Hafs and Warsh do not number every surah alike.
@immutable
class QuranAyaRange {
  const QuranAyaRange(this.fromSurah, this.fromAya, this.toSurah, this.toAya, this.color);

  final int fromSurah;
  final int fromAya;
  final int toSurah;
  final int toAya;
  final Color color;

  bool contains(int surah, int aya) =>
      (surah > fromSurah || surah == fromSurah && aya >= fromAya) &&
      (surah < toSurah || surah == toSurah && aya <= toAya);

  @override
  bool operator ==(Object other) =>
      other is QuranAyaRange &&
      other.fromSurah == fromSurah &&
      other.fromAya == fromAya &&
      other.toSurah == toSurah &&
      other.toAya == toAya &&
      other.color == color;

  @override
  int get hashCode => Object.hash(fromSurah, fromAya, toSurah, toAya, color);

  @override
  String toString() => 'QuranAyaRange($fromSurah:$fromAya-$toSurah:$toAya)';
}
