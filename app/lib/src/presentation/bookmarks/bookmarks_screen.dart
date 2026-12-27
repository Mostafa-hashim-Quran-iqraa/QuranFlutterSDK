import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

import '../../app_strings.dart';
import '../../data/app_models.dart';
import '../../data/app_stores.dart';
import '../../theme/app_colors.dart';
import '../quran/quran_reader_config.dart';
import '../quran/quran_screen.dart';

/// Juz / surah / bookmarks tabs (the Android `BookmarksActivity`).
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key, required this.config});

  /// Passed on to the Quran screen opened from here.
  final QuranReaderConfig config;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: QuranDataGuard(
          versionNumber: config.quranPagesVersion,
          needsFonts: false,
          child: _BookmarksBody(config: config),
        ),
      ),
    );
  }
}

class _BookmarksBody extends StatefulWidget {
  const _BookmarksBody({required this.config});
  final QuranReaderConfig config;

  @override
  State<_BookmarksBody> createState() => _BookmarksBodyState();
}

class _BookmarksBodyState extends State<_BookmarksBody> {
  List<BookmarkModel> _bookmarks = const [];
  List<JuzIndexItem>? _juzList;
  List<SurahListItem>? _surahList;

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
    _loadIndex();
  }

  Future<void> _loadIndex() async {
    List<JuzIndexItem> juz;
    List<SurahListItem> surahs;
    try {
      final version = widget.config.quranPagesVersion;
      juz = await QuranLib.search.getJuzIndex(version: version);
      surahs = await QuranLib.search.getSurahList(version: version);
    } on Object {
      juz = const [];
      surahs = const [];
    }
    if (!mounted) return;
    setState(() {
      _juzList = juz;
      _surahList = surahs;
    });
  }

  Future<void> _loadBookmarks() async {
    final list = await BookmarkManager.getBookmarks(widget.config.quranPagesVersion);
    if (mounted) setState(() => _bookmarks = list);
  }

  Future<void> _open(int page, {int aya = -1, int surahId = -1}) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => QuranScreen(
        config: widget.config.copyWith(
          pageToOpen: page,
          ayaNumberInSuraToHighlight: aya,
          surahIdToHighlight: surahId,
        ),
      ),
    ));
    // Bookmarks may have changed on the Quran screen.
    _loadBookmarks();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.adaptive.arrow_back, color: AppColors.colorPrimaryDark),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Text(AppStrings.of(context).bookmarks,
                    style: const TextStyle(color: AppColors.colorPrimaryDark, fontSize: 16)),
              ],
            ),
          ),
          const TabBar(
            labelColor: AppColors.colorPrimary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: AppColors.colorPrimary,
            labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            tabs: [Tab(text: 'الأجزاء'), Tab(text: 'السور'), Tab(text: 'المرجعيات')],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _listOrState(
                  _juzList,
                  (juz) => _JuzItem(
                    juz: juz,
                    onTap: () => _open(juz.surahs.isEmpty ? 1 : juz.surahs.first.page),
                  ),
                ),
                _listOrState(
                  _surahList,
                  (surah) => _SurahItem(surah: surah, onTap: () => _open(surah.page)),
                ),
                _bookmarks.isEmpty
                    ? const _EmptyState('لا توجد مرجعيات محفوظة')
                    : _divided(_bookmarks.length, (i) {
                        final bm = _bookmarks[i];
                        return _BookmarkItem(
                          bookmark: bm,
                          onTap: () => _open(bm.page, aya: bm.ayah, surahId: bm.surahId),
                          onDelete: () async {
                            await BookmarkManager.removeBookmark(
                                widget.config.quranPagesVersion, bm.surahId, bm.ayah);
                            _loadBookmarks();
                          },
                        );
                      }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _listOrState<T>(List<T>? items, Widget Function(T) builder) {
    if (items == null) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.colorPrimary, strokeWidth: 2));
    }
    if (items.isEmpty) return const _EmptyState('لا توجد بيانات');
    return _divided(items.length, (i) => builder(items[i]));
  }

  Widget _divided(int count, Widget Function(int) builder) => ListView.separated(
        itemCount: count,
        itemBuilder: (_, i) => builder(i),
        separatorBuilder: (_, _) =>
            const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.divider),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Center(
      child: Text(message, style: const TextStyle(color: Colors.grey, fontSize: 15)));
}

class _PageBadge extends StatelessWidget {
  const _PageBadge(this.page);
  final int page;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('صفحة', style: TextStyle(color: Colors.grey, fontSize: 9)),
          Text('$page',
              style: const TextStyle(
                  color: AppColors.colorPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
        ],
      );
}

class _NumberCircleBadge extends StatelessWidget {
  const _NumberCircleBadge(this.number);
  final int number;

  @override
  Widget build(BuildContext context) => Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.colorPrimary.withValues(alpha: 0.10),
        ),
        child: Text('$number',
            style: const TextStyle(
                color: AppColors.colorPrimary, fontSize: 11, fontWeight: FontWeight.w600)),
      );
}

class _JuzItem extends StatelessWidget {
  const _JuzItem({required this.juz, required this.onTap});

  final JuzIndexItem juz;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = juz.surahs.isEmpty ? '' : juz.surahs.first.firstAyaText;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    _NumberCircleBadge(juz.juzId),
                    const SizedBox(width: 6),
                    Text(juz.juzNameAr,
                        style: const TextStyle(
                            color: AppColors.colorPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold)),
                  ]),
                  if (preview.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(color: Color(0xFF555555), fontSize: 13)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _PageBadge(juz.surahs.isEmpty ? 1 : juz.surahs.first.page),
          ],
        ),
      ),
    );
  }
}

class _SurahItem extends StatelessWidget {
  const _SurahItem({required this.surah, required this.onTap});

  final SurahListItem surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _NumberCircleBadge(surah.surahId),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(surah.surahNameAr,
                        style: const TextStyle(
                            color: AppColors.colorPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold)),
                    Text('${surah.ayaCount} آية',
                        style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
              _PageBadge(surah.page),
            ],
          ),
        ),
      );
}

class _BookmarkItem extends StatelessWidget {
  const _BookmarkItem({required this.bookmark, required this.onTap, required this.onDelete});

  final BookmarkModel bookmark;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _PageBadge(bookmark.page),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.colorPrimary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('آية ${bookmark.ayah}',
                            style: const TextStyle(color: AppColors.colorPrimary, fontSize: 12)),
                      ),
                      const SizedBox(width: 6),
                      Text('سورة ${bookmark.surahName}',
                          style: const TextStyle(
                              color: AppColors.colorPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                    ]),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(bookmark.ayaText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(color: Color(0xFF333333), fontSize: 14)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'حذف',
                onPressed: onDelete,
                style: IconButton.styleFrom(
                  side: const BorderSide(color: AppColors.divider),
                ),
                icon: const Icon(Icons.delete, color: AppColors.deleteRed, size: 18),
              ),
            ],
          ),
        ),
      );
}
