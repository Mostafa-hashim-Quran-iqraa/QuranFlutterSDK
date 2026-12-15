import 'package:flutter/widgets.dart';

/// Places a menu above a word, or below it when there is no room above,
/// keeping it inside the screen horizontally (the Android
/// `WordMenuPositionProvider`).
///
/// [wordRect] must be in the coordinate space of the [CustomSingleChildLayout]
/// that uses this delegate, e.g. a full-screen overlay.
///
/// ```dart
/// CustomSingleChildLayout(
///   delegate: WordMenuPositionDelegate(wordRect: rect),
///   child: myMenu,
/// )
/// ```
class WordMenuPositionDelegate extends SingleChildLayoutDelegate {
  WordMenuPositionDelegate({required this.wordRect, this.margin = 6});

  final Rect wordRect;
  final double margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final above = wordRect.top - childSize.height - margin;
    final y = above >= 0 ? above : wordRect.bottom + margin;
    final maxX = (size.width - childSize.width).clamp(0.0, double.infinity);
    final x = wordRect.left.clamp(0.0, maxX);
    return Offset(x, y.clamp(0.0, (size.height - childSize.height).clamp(0.0, double.infinity)));
  }

  @override
  bool shouldRelayout(WordMenuPositionDelegate oldDelegate) =>
      oldDelegate.wordRect != wordRect || oldDelegate.margin != margin;
}
