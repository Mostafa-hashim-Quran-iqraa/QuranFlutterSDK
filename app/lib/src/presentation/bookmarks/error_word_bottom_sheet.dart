import 'package:material_ui/material_ui.dart';

import '../../data/app_models.dart';
import '../../theme/app_colors.dart';

/// Details of a word flagged as a memorisation error.
Future<void> showErrorWordBottomSheet(BuildContext context, WordErrorModel word) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(word.wordText,
              style: const TextStyle(fontSize: 26, color: AppColors.errorRed)),
          const SizedBox(height: 12),
          const Divider(color: AppColors.divider),
          _InfoRow(label: 'السورة', value: '${word.surahName} (${word.surahId})'),
          _InfoRow(label: 'الآية', value: '${word.ayah}'),
          _InfoRow(label: 'الصفحة', value: '${word.page}'),
          const Divider(color: AppColors.divider),
          const SizedBox(height: 12),
          const Text('تم تحديد خطأ حفظ',
              style: TextStyle(
                  fontSize: 14, color: AppColors.errorRed, fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
            Text(value, style: const TextStyle(fontSize: 15, color: Colors.black)),
          ],
        ),
      );
}
