import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

import '../../theme/app_colors.dart';
import 'quran_controller.dart';

/// Juz / surah index. Returns the page of the tapped surah, or null.
Future<int?> showQuranIndexBottomSheet(
  BuildContext context, {
  required QuranController controller,
  required Color fontColor,
  required Color bgColor,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bgColor,
    // The lists scroll inside the sheet; dragging must not dismiss it.
    enableDrag: false,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.92,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => _QuranIndexContent(
          controller: controller,
          fontColor: fontColor,
        ),
      ),
    ),
  );
}

class _QuranIndexContent extends StatefulWidget {
  const _QuranIndexContent({required this.controller, required this.fontColor});

  final QuranController controller;
  final Color fontColor;

  @override
  State<_QuranIndexContent> createState() => _QuranIndexContentState();
}

class _QuranIndexContentState extends State<_QuranIndexContent> {
  final _surahScroll = ScrollController();
  int _lastJuz = -1;

  @override
  void dispose() {
    _surahScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final fontColor = widget.fontColor;
    // Scroll the surah list to the top whenever the juz changes.
    if (_lastJuz != controller.selectedJuzId) {
      _lastJuz = controller.selectedJuzId;
      if (_surahScroll.hasClients) _surahScroll.jumpTo(0);
    }
    final selectedJuz =
        controller.juzIndex.where((j) => j.juzId == controller.selectedJuzId).firstOrNull;

    final quarters = [
      for (final q in controller.quarters)
        if (q.juzId == controller.selectedJuzId) q,
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(Icons.list, color: fontColor),
              ),
              const SizedBox(width: 6),
              Text('فهرس المصحف',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                      color: fontColor, fontSize: 16, fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                tooltip: 'Close index',
                icon: Icon(Icons.close, color: fontColor),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: fontColor.withValues(alpha: 0.12)),
        Expanded(
          child: controller.juzIndex.isEmpty
              ? Center(child: CircularProgressIndicator(color: fontColor, strokeWidth: 2.5))
              : Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        itemCount: controller.juzIndex.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (context, i) {
                          final juz = controller.juzIndex[i];
                          return _JuzNumberItem(
                            juz: juz,
                            isSelected: juz.juzId == controller.selectedJuzId,
                            fontColor: fontColor,
                            onTap: () => controller.selectJuz(juz.juzId),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: AppColors.gray100,
                        child: ListView.separated(
                          controller: _surahScroll,
                          itemCount: (selectedJuz?.surahs.length ?? 0) + quarters.length,
                          separatorBuilder: (_, _) => Divider(
                              height: 0.5,
                              thickness: 0.5,
                              color: fontColor.withValues(alpha: 0.06)),
                          itemBuilder: (context, i) {
                            final surahs = selectedJuz!.surahs;
                            if (i >= surahs.length) {
                              final quarter = quarters[i - surahs.length];
                              return _IndexItem(
                                title: 'الحزب ${quarter.hizbId} - الربع ${quarter.numberInHizb}',
                                page: quarter.page,
                                text: quarter.firstAyaText,
                                fontColor: fontColor,
                                onTap: () => Navigator.of(context).pop(quarter.page),
                              );
                            }
                            final entry = surahs[i];
                            return _IndexItem(
                              title: 'سورة ${entry.surahNameAr}',
                              page: entry.page,
                              text: entry.firstAyaText,
                              fontColor: fontColor,
                              onTap: () => Navigator.of(context).pop(entry.page),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _JuzNumberItem extends StatelessWidget {
  const _JuzNumberItem({
    required this.juz,
    required this.isSelected,
    required this.fontColor,
    required this.onTap,
  });

  final JuzIndexItem juz;
  final bool isSelected;
  final Color fontColor;
  final VoidCallback onTap;

  static const _selectedColor = Color(0xFF1565C0);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(8);
    return Material(
      color: isSelected ? _selectedColor.withValues(alpha: 0.08) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          width: isSelected ? 2 : 1,
          color: isSelected ? _selectedColor : fontColor.withValues(alpha: 0.18),
        ),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Center(
            child: Text(
              juz.juzNameAr,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: isSelected ? _selectedColor : fontColor,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IndexItem extends StatelessWidget {
  const _IndexItem({
    required this.title,
    required this.page,
    required this.text,
    required this.fontColor,
    required this.onTap,
  });

  final String title;
  final int page;
  final String text;
  final Color fontColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(title,
                    style: TextStyle(
                        color: fontColor, fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(width: 10),
                Flexible(
                  child: Text('صفحة ($page)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: fontColor.withValues(alpha: 0.85), fontSize: 14)),
                ),
              ],
            ),
            Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fontColor.withValues(alpha: 0.55), fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
