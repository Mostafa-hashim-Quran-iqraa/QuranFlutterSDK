import 'package:flutter/widgets.dart';

/// Remembers how a page turn started, for [QuranPagePhysics].
class QuranPageTurn {
  double? _from;
  double? _target;

  static const _minVelocity = 100.0;
  static const _minMove = 0.2;

  /// How many pages quick flicks can be ahead of what is on the screen.
  static const _maxLag = 4;

  /// The pager was moved some other way: the last turn no longer counts.
  void reset() => _target = null;

  /// Wraps the pager, to know when a finger takes hold of the page.
  bool onNotification(ScrollNotification notification) {
    if (notification case ScrollStartNotification(
      depth: 0,
      dragDetails: != null,
      :final metrics,
    )) {
      _from = _pageOf(metrics);
    }
    return false;
  }

  static double _pageOf(ScrollMetrics metrics) =>
      metrics.pixels / metrics.viewportDimension;

  /// The page to settle on, from [page] with the finger's [velocity].
  double settle(double page, double velocity) {
    // The page being left, or, when the last turn has not ended yet, the one
    // it was going to: quick flicks each count.
    final last = _target;
    double near(double page) =>
        last != null && (page - last).abs() < _maxLag ? last : page.roundToDouble();
    final from = _from;
    _from = null;
    if (from == null) return _target = near(page);

    final moved = page - from;
    final base = near(from);
    final int direction;
    if (velocity.abs() > _minVelocity) {
      // A flick back to where the drag came from only undoes it.
      direction = moved * velocity < 0 ? 0 : velocity.sign.toInt();
    } else {
      direction = moved.abs() > _minMove ? moved.sign.toInt() : 0;
    }
    return _target = base + direction;
  }
}

/// Turns one page for a flick, or for a drag past a fifth of the page. The
/// default needs half a page when the flick's speed is lost, and drops a flick
/// made before the last page has settled.
class QuranPagePhysics extends PageScrollPhysics {
  const QuranPagePhysics(this.turn, {super.parent});

  final QuranPageTurn turn;

  @override
  QuranPagePhysics applyTo(ScrollPhysics? ancestor) =>
      QuranPagePhysics(turn, parent: buildParent(ancestor));

  /// Settles in about a third of a second.
  @override
  SpringDescription get spring =>
      SpringDescription.withDampingRatio(mass: 0.5, stiffness: 200, ratio: 1);

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final page = turn.settle(QuranPageTurn._pageOf(position), velocity);
    final target = (page * position.viewportDimension)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity,
        tolerance: tolerance);
  }
}
