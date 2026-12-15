# QuranFlutterSDK

A Flutter port of the Android `QuranSDK` (Kotlin / Compose).

```
QuranFlutterSDK/
├── quran_lib/   ← the SDK, a standalone Flutter package (was the Android `quranLib` module)
└── app/         ← demo app that uses quran_lib through a path dependency (was the Android `app` module)
```

## Running the demo app

```powershell
cd app
flutter pub get
flutter run
```

`app/android` and `app/ios` are generated (`flutter create`), and the Android manifest already
has the `INTERNET` permission the SDK needs to download the Mushaf database and fonts at first launch.

Requirements: Flutter >= 3.47 (uses `package:material_ui`; tested on Flutter 3.50.3 / Dart 3.14).

## Using quran_lib

```yaml
dependencies:
  quran_lib:
    path: ../quran_lib
```

```dart
import 'package:quran_lib/quran_lib.dart';

QuranPageCanvasModeScreen(
  quranPagesVersion: QuranConstants.versionKingFahd1441,
  pageToOpen: 1,
  highlightType: QuranConstants.highlightTypeAya,
  bookmarkedAyas: const [(2, 255)],          // (surahId, ayah)
  errorWordLocations: const {'1:2:3'},       // word locations
  navigator: navigator,                      // QuranPageNavigator, to jump pages
  onWordLongPressed: (type, word, rect, ayah, ayahWords, page) { ... },
  onClickSurahName: (surah) { ... },
  onClickJuzName: (juz) { ... },
  onPageChanged: (page) { ... },
)
```

`QuranPageCanvasModeScreen` wraps itself in `QuranDataGuard`, which downloads and
extracts the database, JSON and per-page fonts (with progress and retry UI) before
showing the pages. You can also use `QuranDataGuard` around your own screens
(`needsFonts: false` if you only need the index/search data).

Other public API:

| Android (Kotlin)                         | Flutter (Dart)                                   |
|------------------------------------------|--------------------------------------------------|
| `QuranPageCanvasModeScreen` (Compose)    | `QuranPageCanvasModeScreen` (widget)             |
| `QuranPageTextModeScreen`                | `QuranPageTextModeScreen`                        |
| `QuranDataGuard`                         | `QuranDataGuard`                                 |
| Hilt-injected `QuranRepository`          | `QuranLib.repository`                            |
| `QuranSearchUseCase`                     | `QuranLib.search` (`searchAyas`, `getJuzIndex`, `getSurahList`) |
| `QuranDownloadManager`                   | `QuranDownloadManager` / `QuranSetupController`  |
| `pageToOpen` state change                | `QuranPageNavigator.goToPage(page)`              |

Storage defaults to `<app support dir>/quran_lib`; override with `QuranLib.setStorageRoot(path)`.

## Notes on the port

- Rendering follows the Kotlin canvas math (16 lines, per-page QCF fonts, justified RTL lines,
  surah header and basmala images tinted with the chosen colours).
- Fixed from the original: words got the wrong `chapterId` (the map was keyed by global aya id
  but looked up by aya number); opening the same page twice did nothing (now `QuranPageNavigator`).
- The Lottie loader is replaced by a `CircularProgressIndicator`. `amiri_quran.ttf` was an empty
  file in the original, so it was not carried over.

## Tests

```powershell
cd quran_lib
flutter test
```
