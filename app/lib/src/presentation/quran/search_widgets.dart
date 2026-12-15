import 'package:material_ui/material_ui.dart';
import 'package:quran_lib/quran_lib.dart';

/// Search field shown in place of the app bar.
class QuranSearchBar extends StatelessWidget {
  const QuranSearchBar({
    super.key,
    required this.onQueryChange,
    required this.onClose,
    required this.fontColor,
  });

  final ValueChanged<String> onQueryChange;
  final VoidCallback onClose;
  final Color fontColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close search',
            icon: Icon(Icons.close, color: fontColor),
            onPressed: onClose,
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: fontColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                autofocus: true,
                onChanged: onQueryChange,
                textInputAction: TextInputAction.search,
                cursorColor: fontColor,
                style: TextStyle(color: fontColor, fontSize: 14),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  hintText: 'ابحث في القرآن الكريم...',
                  hintTextDirection: TextDirection.rtl,
                  hintStyle: TextStyle(color: fontColor.withValues(alpha: 0.45), fontSize: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Search results shown over the Mushaf page.
class SearchResultsDropdown extends StatelessWidget {
  const SearchResultsDropdown({
    super.key,
    required this.results,
    required this.isLoading,
    required this.fontColor,
    required this.bgColor,
    required this.onItemClick,
  });

  final List<AyaModel> results;
  final bool isLoading;
  final Color fontColor;
  final Color bgColor;
  final ValueChanged<AyaModel> onItemClick;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(bottom: Radius.circular(12));
    return Material(
      elevation: 6,
      color: bgColor.withValues(alpha: 0.97),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            if (isLoading)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(color: fontColor, strokeWidth: 2),
                  ),
                ),
              ),
            for (final aya in results) ...[
              _AyaSearchItem(aya: aya, fontColor: fontColor, onTap: () => onItemClick(aya)),
              Divider(height: 0.5, thickness: 0.5, color: fontColor.withValues(alpha: 0.08)),
            ],
          ],
        ),
      ),
    );
  }
}

class _AyaSearchItem extends StatelessWidget {
  const _AyaSearchItem({required this.aya, required this.fontColor, required this.onTap});

  final AyaModel aya;
  final Color fontColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final info =
        'سورة ${aya.surah?.id ?? 0} ${aya.surah?.nameAr ?? ''} • آية ${aya.aya ?? ''} • (ص ${aya.page ?? 0})';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(aya.text ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(color: fontColor, fontSize: 15)),
            const SizedBox(height: 3),
            Text(info,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(color: fontColor.withValues(alpha: 0.6), fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
