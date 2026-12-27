import 'package:material_ui/material_ui.dart';

import '../quran_constants.dart';
import '../setup/quran_setup_controller.dart';
import 'quran_colors.dart';
import 'quran_lib_strings.dart';
import 'widgets/quran_status_views.dart';

/// Builds what is shown while the Mushaf loads. [progress] is 0–1 while its
/// files download, otherwise null.
typedef QuranLoadingBuilder = Widget Function(BuildContext context, double? progress);

/// Builds what is shown when the Mushaf could not be downloaded or opened.
typedef QuranErrorBuilder = Widget Function(BuildContext context, VoidCallback retry);

/// Guards any widget that needs the Quran runtime assets.
///
/// Shows a download / extraction progress screen while the required files are
/// missing, then builds [child] once everything is ready.
///
/// ```dart
/// QuranDataGuard(
///   versionNumber: QuranConstants.versionKingFahd1441,
///   child: MyQuranScreen(),
/// )
/// ```
///
/// Data-only screens (index, search, bookmarks) pass `needsFonts: false`.
class QuranDataGuard extends StatefulWidget {
  const QuranDataGuard({
    super.key,
    this.versionNumber = QuranConstants.versionKingFahd1441,
    this.needsFonts = true,
    this.loadingBuilder,
    this.errorBuilder,
    required this.child,
  });

  /// Print version; decides which font pack is downloaded.
  final int versionNumber;

  /// False for screens that only need the DB + JSON.
  final bool needsFonts;

  /// Replace the SDK's own progress and error screens.
  final QuranLoadingBuilder? loadingBuilder;
  final QuranErrorBuilder? errorBuilder;
  final Widget child;

  @override
  State<QuranDataGuard> createState() => _QuranDataGuardState();
}

class _QuranDataGuardState extends State<QuranDataGuard> {
  final _controller = QuranSetupController();

  /// A download cut while the phone was locked goes on when it is opened.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (_controller.state is QuranSetupError) {
        _controller.retry(widget.versionNumber, needsFonts: widget.needsFonts);
      }
    });
    _controller.checkAndSetup(widget.versionNumber, needsFonts: widget.needsFonts);
  }

  @override
  void didUpdateWidget(covariant QuranDataGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.versionNumber != widget.versionNumber ||
        oldWidget.needsFonts != widget.needsFonts) {
      _controller.retry(widget.versionNumber, needsFonts: widget.needsFonts);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = QuranLibStrings.of(context);
    final loading = widget.loadingBuilder;
    final error = widget.errorBuilder;
    void retry() =>
        _controller.retry(widget.versionNumber, needsFonts: widget.needsFonts);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => switch (_controller.state) {
        QuranSetupDone() => widget.child,
        QuranSetupError() when error != null => error(context, retry),
        QuranSetupDownloading(:final progress) when loading != null =>
          loading(context, progress / 100),
        QuranSetupIdle() || QuranSetupExtracting() when loading != null =>
          loading(context, null),
        QuranSetupIdle() => const _WhiteBox(child: QuranLoader(size: 36)),
        QuranSetupDownloading(:final step, :final progress) => _SetupProgress(
            title: strings.holyQuran,
            label: step == QuranSetupStep.fonts
                ? strings.downloadingQuranFonts
                : strings.downloadingQuranData,
            progress: progress / 100,
          ),
        QuranSetupExtracting() => _SetupProgress(
            title: strings.holyQuran,
            label: strings.preparingQuranFiles,
            progress: null,
          ),
        QuranSetupError(:final message, :final isVersionNotAvailable) => _WhiteBox(
            child: QuranErrorView(
              title: strings.downloadingFailed,
              message: isVersionNotAvailable
                  ? strings.versionNotAvailable
                  : message ?? strings.errorWhileDownloadingFiles,
              retryLabel: strings.tryAgain,
              onRetry: retry,
            ),
          ),
      },
    );
  }
}

class _WhiteBox extends StatelessWidget {
  const _WhiteBox({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: Colors.white, child: SizedBox.expand(child: child));
}

class _SetupProgress extends StatelessWidget {
  const _SetupProgress({required this.title, required this.label, required this.progress});

  final String title;
  final String label;

  /// 0–1, or null for an indeterminate bar.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    return _WhiteBox(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, color: QuranColors.colorPrimary)),
              const SizedBox(height: 16),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Color(0xFF555555))),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  color: QuranColors.colorPrimary,
                  backgroundColor: QuranColors.colorPrimary.withValues(alpha: 0.15),
                ),
              ),
              if (progress != null) ...[
                const SizedBox(height: 16),
                Text('${(progress * 100).toInt()}%',
                    style: const TextStyle(fontSize: 13, color: QuranColors.colorPrimary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
