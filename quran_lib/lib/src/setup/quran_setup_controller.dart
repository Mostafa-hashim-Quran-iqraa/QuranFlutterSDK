import 'package:flutter/foundation.dart';

import '../data/quran_download_manager.dart';
import '../data/quran_storage.dart';
import '../quran_lib_config.dart';

/// What is being downloaded.
enum QuranSetupStep { data, fonts }

/// State of the asset check / download done by `QuranDataGuard`.
sealed class QuranSetupState {
  const QuranSetupState();
}

/// Check not started yet.
final class QuranSetupIdle extends QuranSetupState {
  const QuranSetupIdle();
}

/// Downloading a file. [progress] is 0–100.
final class QuranSetupDownloading extends QuranSetupState {
  const QuranSetupDownloading(this.step, this.progress);
  final QuranSetupStep step;
  final int progress;
}

/// Download finished, extracting the zip (or waiting for another screen that
/// is already downloading the same file).
final class QuranSetupExtracting extends QuranSetupState {
  const QuranSetupExtracting();
}

/// Every required file is ready.
final class QuranSetupDone extends QuranSetupState {
  const QuranSetupDone();
}

/// A download or IO error happened. [message] is null when the error had no
/// readable message.
final class QuranSetupError extends QuranSetupState {
  const QuranSetupError(this.message, {this.isVersionNotAvailable = false});
  final String? message;

  /// The database on the server does not have the Mushaf asked for yet.
  final bool isVersionNotAvailable;
}

/// Checks the required files and downloads the missing ones.
class QuranSetupController extends ChangeNotifier {
  QuranSetupController({Future<QuranStorage> Function()? storage})
      : _storage = storage ?? QuranLib.storage;

  final Future<QuranStorage> Function() _storage;

  QuranSetupState _state = const QuranSetupIdle();
  QuranSetupState get state => _state;

  bool _running = false;
  bool _disposed = false;

  void _set(QuranSetupState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  /// Downloads what is missing for [versionNumber].
  ///
  /// [needsFonts] is false for data-only screens (index, search, bookmarks).
  Future<void> checkAndSetup(int versionNumber, {bool needsFonts = true}) async {
    if (_running) return;
    final storage = await _storage();
    final ready = needsFonts
        ? storage.isAllReady(versionNumber)
        : storage.isDataReady(versionNumber);
    if (ready) {
      _set(const QuranSetupDone());
      return;
    }
    _running = true;
    final manager = QuranDownloadManager(storage);
    try {
      if (!storage.isDbReady(versionNumber)) {
        await _runStep(
            QuranSetupStep.data,
            (p, e) => manager.setupDb(
                onProgress: p, onExtracting: e, version: versionNumber));
      }
      if (QuranStorage.needsJson(versionNumber) && !storage.isJsonReady()) {
        await _runStep(QuranSetupStep.data,
            (p, e) => manager.setupJson(onProgress: p, onExtracting: e));
      }
      if (needsFonts && !storage.isFontsReady(versionNumber)) {
        await _runStep(
            QuranSetupStep.fonts,
            (p, e) => manager.setupFonts(versionNumber,
                onProgress: p, onExtracting: e));
      }
      // Freshly downloaded files: forget anything read before.
      QuranLib.repository.clearCache();
      _set(const QuranSetupDone());
    } on QuranVersionNotAvailableException {
      _set(const QuranSetupError(null, isVersionNotAvailable: true));
    } on Object catch (e) {
      final message = e.toString();
      _set(QuranSetupError(message.isEmpty ? null : message));
    } finally {
      _running = false;
    }
  }

  /// Resets the state and checks again (after an error).
  Future<void> retry(int versionNumber, {bool needsFonts = true}) {
    _set(const QuranSetupIdle());
    return checkAndSetup(versionNumber, needsFonts: needsFonts);
  }

  Future<void> _runStep(
    QuranSetupStep step,
    Future<void> Function(DownloadProgress, void Function()) block,
  ) async {
    // Shown until the first progress callback; also covers the case where
    // another screen is already downloading the same file.
    _set(const QuranSetupExtracting());
    await block(
      (pct) => _set(QuranSetupDownloading(step, pct)),
      () => _set(const QuranSetupExtracting()),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
