import 'dart:convert';

import 'package:quran_lib/quran_lib.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_models.dart';

/// What the reader marks belongs to one riwaya, since they do not number the
/// ayas and the words alike. Hafs keeps the [key] it always had.
String riwayaKey(String key, int version) => switch (version) {
      QuranConstants.versionWarsh => '${key}_warsh',
      QuranConstants.versionQalun => '${key}_qalun',
      QuranConstants.versionShubah => '${key}_shubah',
      QuranConstants.versionDuri => '${key}_duri',
      QuranConstants.versionSusi => '${key}_susi',
      _ => key,
    };

/// Bookmarks of each riwaya, stored as a JSON list in shared preferences.
abstract final class BookmarkManager {
  static String _key(int version) => riwayaKey('quran_bookmarks_json', version);

  static Future<List<BookmarkModel>> getBookmarks(int version) async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(_key(version)), BookmarkModel.fromJson);
  }

  static Future<bool> isBookmarked(int version, int surahId, int ayah) async =>
      (await getBookmarks(version)).any((b) => b.surahId == surahId && b.ayah == ayah);

  static Future<void> saveBookmark(int version, BookmarkModel bookmark) async {
    final list = await getBookmarks(version)
      // one entry per aya
      ..removeWhere((b) => b.surahId == bookmark.surahId && b.ayah == bookmark.ayah)
      ..add(bookmark);
    await _persist(version, list);
  }

  static Future<void> removeBookmark(int version, int surahId, int ayah) async {
    final list = await getBookmarks(version)
      ..removeWhere((b) => b.surahId == surahId && b.ayah == ayah);
    await _persist(version, list);
  }

  static Future<void> _persist(int version, List<BookmarkModel> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(version), jsonEncode([for (final b in list) b.toJson()]));
  }
}

/// Words flagged as errors in each riwaya, stored as a JSON list in shared
/// preferences.
abstract final class WordErrorManager {
  static String _key(int version) => riwayaKey('quran_word_errors', version);

  static Future<List<WordErrorModel>> getErrorWords(int version) async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(_key(version)), WordErrorModel.fromJson);
  }

  static Future<void> saveErrorWord(int version, WordErrorModel word) async {
    final list = await getErrorWords(version);
    if (list.any((w) => w.location == word.location)) return;
    await _persist(version, list..add(word));
  }

  static Future<void> removeErrorWord(int version, String location) async {
    final list = await getErrorWords(version)
      ..removeWhere((w) => w.location == location);
    await _persist(version, list);
  }

  static Future<void> _persist(int version, List<WordErrorModel> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(version), jsonEncode([for (final w in list) w.toJson()]));
  }
}

/// The daily portion of each riwaya: its first and last ayas.
abstract final class WardManager {
  static String _key(int version) => riwayaKey('quran_ward', version);

  static Future<WardModel?> getWard(int version) async {
    final prefs = await SharedPreferences.getInstance();
    final parts = [
      for (final p in (prefs.getString(_key(version)) ?? '').split(','))
        ?int.tryParse(p),
    ];
    return parts.length == 4 ? WardModel(parts[0], parts[1], parts[2], parts[3]) : null;
  }

  static Future<void> saveWard(int version, WardModel? ward) async {
    final prefs = await SharedPreferences.getInstance();
    if (ward == null) {
      await prefs.remove(_key(version));
    } else {
      await prefs.setString(_key(version),
          [ward.fromSurah, ward.fromAya, ward.toSurah, ward.toAya].join(','));
    }
  }
}

List<T> _decode<T>(String? json, T Function(Map<String, dynamic>) fromJson) {
  if (json == null || json.isEmpty) return <T>[];
  try {
    final list = jsonDecode(json) as List;
    return [for (final item in list) fromJson(Map<String, dynamic>.from(item as Map))];
  } on Object {
    return <T>[];
  }
}
