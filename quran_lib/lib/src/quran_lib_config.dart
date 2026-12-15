import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'data/quran_repository.dart';
import 'data/quran_storage.dart';

/// Entry point for the SDK services.
///
/// Nothing has to be called before using the widgets: the assets are stored
/// under the app-support directory by default. Call [setStorageRoot] first if
/// they must live somewhere else.
abstract final class QuranLib {
  static Future<QuranStorage>? _storage;

  /// Where the downloaded assets are stored.
  static Future<QuranStorage> storage() => _storage ??= _defaultStorage();

  static Future<QuranStorage> _defaultStorage() async {
    final dir = await getApplicationSupportDirectory();
    return QuranStorage(p.join(dir.path, 'quran_lib'));
  }

  /// Stores the assets under [path] instead of the default folder.
  static void setStorageRoot(String path) {
    _storage = Future.value(QuranStorage(path));
    repository.clearCache();
  }

  /// Shared repository used by every SDK widget.
  static final QuranRepository repository =
      QuranRepositoryImpl(storage: storage);

  /// Search / index helpers (the Android `QuranSearchUseCase`).
  static final QuranSearchUseCase search = QuranSearchUseCase(repository);
}
