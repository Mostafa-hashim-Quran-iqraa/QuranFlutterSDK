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

## Using quran_lib in another project

Add it from GitHub in the project's `pubspec.yaml`, then run `flutter pub get`:

```yaml
dependencies:
  quran_lib:
    git:
      url: https://github.com/Mostafa-hashim-Quran-iqraa/QuranFlutterSDK.git
      path: quran_lib     # the package lives in this sub-folder of the repo
      ref: v1.4.0         # a tag (recommended), a branch, or a commit
```

- Pin `ref` to a tag so a project does not change when new commits land. To move a project
  to a newer release, change `ref` and run `flutter pub upgrade quran_lib`.
- Without `ref`, pub uses the latest commit of the default branch at the time of `pub get`
  and keeps it in `pubspec.lock` until `flutter pub upgrade`.
- On Android the app needs `<uses-permission android:name="android.permission.INTERNET" />`
  in `android/app/src/main/AndroidManifest.xml` (the Mushaf data is downloaded on first launch).
- Needs Flutter >= 3.47 (Dart >= 3.10).
- If the repository is private, every machine (and CI) that runs `pub get` needs git access to it.

Inside this repo, the demo app uses it by path instead:

```yaml
dependencies:
  quran_lib:
    path: ../quran_lib
```

### Releasing a new version

1. Change `version:` in `quran_lib/pubspec.yaml` (e.g. `1.4.0`).
2. Commit and push.
3. Tag the commit and push the tag:

```powershell
git tag v1.4.0
git push origin v1.4.0
```

4. In each project, set `ref: v1.4.0` and run `flutter pub upgrade quran_lib`.

### Minimal example

```dart
import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

void main() => runApp(const MaterialApp(
      home: Scaffold(body: QuranPageCanvasModeScreen(pageToOpen: 1)),
    ));
```

```dart
import 'package:quran_lib/quran_lib.dart';

QuranPageCanvasModeScreen(
  quranPagesVersion: QuranConstants.versionKingFahd1441,
  pageToOpen: 1,
  highlightType: QuranConstants.highlightTypeAya,
  bookmarkedAyas: const [(2, 255)],          // (surahId, ayah)
  errorWordLocations: const {'1:2:3'},       // word locations
  errorBackgroundColor: const Color(0x33E53935), // behind them, for the tajweed fonts
  hiddenWordLocations: const {'1:2:4'},      // not drawn: their places stay empty
  focusedWordLocation: '1:2:3',              // over focusedWordColor, and scrolled to
  highlightedRanges: const [                 // e.g. a daily portion, from aya to aya
    QuranAyaRange(2, 1, 2, 20, Color(0x4443A047)),
  ],
  suraFrame: QuranSuraFrame.madinahFine,     // QuranSuraFrame.none: no frame
  suraHeaderColor: null,                     // null: the frame's own colours
  pageBorder: QuranPageBorder.hafs,          // default QuranPageBorder.none
  pageBorderColor: Colors.teal,              // null: the border's own colours
  navigator: navigator,                      // QuranPageNavigator, to jump pages
  onWordLongPressed: (type, word, rect, ayah, ayahWords, page) { ... },
  onClickSurahName: (surah) { ... },
  onClickJuzName: (juz) { ... },
  onPageChanged: (page) { ... },
  fontScale: 1.5,                            // 1 = the printed page
  showHeader: false,                         // hide the juz and surah names
  headerColor: Colors.grey,                  // their colour (default: fontColor)
  showQuarterToast: true,                    // "ربع الحزب 2" on turning to its page (default: false)
  loadingBuilder: (context, progress) => ..., // progress: 0-1, or null
  errorBuilder: (context, retry) => ...,
)
```

**Riwayat.** Besides Hafs (`versionKingFahd1441`, `versionKingFahd1441Colored`),
`quranPagesVersion` takes `versionWarsh`, `versionQalun`, `versionShubah`, `versionDuri` and
`versionSusi`. Their pages are drawn with one KFGQPC font each, shipped in the package, and
their words, surah names, quarters and index come from the same downloaded database. Pass the
same `version:` to `QuranLib.search` (`searchAyas`, `getJuzIndex`, `getSurahList`,
`getQuarters`). If the server's database has no tables for a riwaya yet, the guard says so
(`QuranVersionNotAvailableException`).

**Database updates.** The database carries a version (`.quran_db_version`). When the library
needs a newer one it downloads it again, and keeps using the old one if that download fails.
A cut download goes on from where it stopped.

**Frames.** The surah frame and page border pictures and their licences are in
`quran_lib/assets/frames/` and `quran_lib/LICENSES/frames/`. The `QuranSuraFrame.quranAndroid`
frame comes from quran_android, under GPL-3; leave it out of closed-source apps.

**Font size.** At `fontScale: 1` the page is the printed Mushaf's, line by line. Above it, the
same words flow in order into as many lines as they need and the page scrolls down. Every page
keeps its own words; no word is split. (`QuranPageTextModeScreen` has no `fontScale`.)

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
| `QuranSearchUseCase`                     | `QuranLib.search` (`searchAyas`, `getJuzIndex`, `getSurahList`, `getQuarters`) |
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

To also check all 604 pages with the real files (every word at every font size), point it at a
folder the SDK has downloaded to:

```powershell
flutter test --dart-define=QURAN_DATA=<folder>
```
