/// Flutter SDK for rendering the Holy Quran (Mushaf): canvas page rendering,
/// word-level interaction, bookmarks/error highlights, search, juz & surah
/// index and runtime asset downloading.
library;

export 'src/data/quran_download_manager.dart'
    show QuranDownloadManager, DownloadProgress, QuranVersionNotAvailableException;
export 'src/data/quran_repository.dart'
    show QuranRepository, QuranRepositoryImpl, QuranSearchUseCase;
export 'src/data/quran_storage.dart' show QuranStorage;
export 'src/models/quran_models.dart';
export 'src/presentation/canvas/quran_canvas_mode_screen.dart'
    show QuranPageCanvasModeScreen, QuranWordLongPressCallback;
export 'src/presentation/quran_aya_range.dart';
export 'src/presentation/quran_colors.dart';
export 'src/presentation/quran_data_guard.dart';
export 'src/presentation/quran_frames.dart' show QuranSuraFrame, QuranPageBorder;
export 'src/presentation/quran_lib_strings.dart';
export 'src/presentation/quran_page_border.dart' show QuranPageBorderBox;
export 'src/presentation/quran_page_navigator.dart';
export 'src/presentation/text/quran_text_mode_screen.dart';
export 'src/presentation/word_menu_position_delegate.dart';
export 'src/quran_constants.dart';
export 'src/quran_lib_config.dart';
export 'src/setup/quran_setup_controller.dart';
export 'src/util/arabic_utils.dart' show toArabicNumber, stripTashkeel;
