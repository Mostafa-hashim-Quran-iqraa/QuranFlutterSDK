import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/quran_models.dart';
import '../../quran_constants.dart';
import '../../quran_lib_config.dart';
import '../quran_lib_strings.dart';

/// Shows a short message over [child] when the reader turns to a page where a
/// quarter of a hizb starts. Pages passed quickly show none.
class QuranQuarterToast extends StatefulWidget {
  const QuranQuarterToast({
    super.key,
    required this.enabled,
    required this.page,
    required this.background,
    required this.foreground,
    required this.child,
    this.version = QuranConstants.versionKingFahd1441,
    this.load,
  });

  final bool enabled;

  /// The page on the screen (1-based).
  final ValueListenable<int> page;
  final Color background;
  final Color foreground;
  final Widget child;

  /// Whose quarters are named: each riwaya has its own.
  final int version;

  /// [QuranSearchUseCase.getQuarters] of [version] when null.
  final Future<List<QuarterIndexItem>> Function()? load;

  @override
  State<QuranQuarterToast> createState() => _QuranQuarterToastState();
}

class _QuranQuarterToastState extends State<QuranQuarterToast> {
  /// The time a page turn takes to end.
  static const _delay = Duration(milliseconds: 250);
  static const _duration = Duration(seconds: 2);
  static const _fade = Duration(milliseconds: 200);

  List<QuarterIndexItem>? _quarters;
  Timer? _timer;

  /// The quarters named; they stay while the message fades out.
  List<QuarterIndexItem> _shown = const [];
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    widget.page.addListener(_onPage);
  }

  @override
  void didUpdateWidget(QuranQuarterToast oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      oldWidget.page.removeListener(_onPage);
      widget.page.addListener(_onPage);
    }
    if (oldWidget.version != widget.version) _quarters = null;
    if (!widget.enabled) {
      _timer?.cancel();
      _visible = false;
    }
  }

  @override
  void dispose() {
    widget.page.removeListener(_onPage);
    _timer?.cancel();
    super.dispose();
  }

  void _onPage() {
    if (!widget.enabled) return;
    _hide();
    _timer = Timer(_delay, _show);
  }

  void _hide() {
    _timer?.cancel();
    if (_visible) setState(() => _visible = false);
  }

  Future<void> _show() async {
    final page = widget.page.value;
    try {
      final version = widget.version;
      final quarters = await (widget.load?.call() ??
          QuranLib.search.getQuarters(version: version));
      if (widget.version == version) _quarters ??= quarters;
    } on Object catch (e) {
      debugPrint('quran_lib: the quarters were not loaded: $e');
      return;
    }
    if (!mounted || !widget.enabled || widget.page.value != page || _quarters == null) {
      return;
    }
    final here = [
      for (final quarter in _quarters!)
        if (quarter.page == page) quarter,
    ];
    if (here.isEmpty) return;
    setState(() {
      _shown = here;
      _visible = true;
    });
    _timer?.cancel();
    _timer = Timer(_duration, _hide);
  }

  @override
  Widget build(BuildContext context) {
    final strings = QuranLibStrings.of(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (widget.enabled)
          Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _visible ? 1 : 0,
                duration: _fade,
                child: Center(
                  child: _shown.isEmpty
                      ? null
                      : Semantics(
                          liveRegion: true,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: widget.background,
                              shape: const StadiumBorder(),
                            ),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                              child: Text(
                                _shown.map(strings.quarterName).join('\n'),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: widget.foreground, fontSize: 16),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
