import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_models.dart';

/// Bookmarks stored as a JSON list in shared preferences.
abstract final class BookmarkManager {
  static const _key = 'quran_bookmarks_json';

  static Future<List<BookmarkModel>> getBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(_key), BookmarkModel.fromJson);
  }

  static Future<bool> isBookmarked(int surahId, int ayah) async =>
      (await getBookmarks()).any((b) => b.surahId == surahId && b.ayah == ayah);

  static Future<void> saveBookmark(BookmarkModel bookmark) async {
    final list = await getBookmarks()
      // one entry per aya
      ..removeWhere((b) => b.surahId == bookmark.surahId && b.ayah == bookmark.ayah)
      ..add(bookmark);
    await _persist(list);
  }

  static Future<void> removeBookmark(int surahId, int ayah) async {
    final list = await getBookmarks()
      ..removeWhere((b) => b.surahId == surahId && b.ayah == ayah);
    await _persist(list);
  }

  static Future<void> _persist(List<BookmarkModel> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode([for (final b in list) b.toJson()]));
  }
}

/// Words flagged as errors, stored as a JSON list in shared preferences.
abstract final class WordErrorManager {
  static const _key = 'quran_word_errors';

  static Future<List<WordErrorModel>> getErrorWords() async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.getString(_key), WordErrorModel.fromJson);
  }

  static Future<void> saveErrorWord(WordErrorModel word) async {
    final list = await getErrorWords();
    if (list.any((w) => w.location == word.location)) return;
    await _persist(list..add(word));
  }

  static Future<void> removeErrorWord(String location) async {
    final list = await getErrorWords()
      ..removeWhere((w) => w.location == location);
    await _persist(list);
  }

  static Future<void> _persist(List<WordErrorModel> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode([for (final w in list) w.toJson()]));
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
