import 'package:material_ui/material_ui.dart';

import '../quran_colors.dart';

/// Centred spinner used while something loads.
class QuranLoader extends StatelessWidget {
  const QuranLoader({super.key, this.color = QuranColors.colorPrimary, this.size = 40});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox.square(
          dimension: size,
          child: CircularProgressIndicator(color: color, strokeWidth: 3),
        ),
      );
}

/// Error message with a retry button.
class QuranErrorView extends StatelessWidget {
  const QuranErrorView({
    super.key,
    required this.title,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    this.titleColor = QuranColors.errorHighlight,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;
  final Color titleColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, color: titleColor)),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                // A long one never pushes the button off the screen.
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF555555))),
            const SizedBox(height: 20),
            Material(
              color: QuranColors.colorPrimary,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onRetry,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  child: Text(retryLabel,
                      style: const TextStyle(color: Colors.white, fontSize: 14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
