import 'package:flutter/animation.dart';

/// One shared motion set for the app.
///
/// Motion here is meant to explain a change, not decorate it: a tab swap, a
/// card arriving, a sheet opening. Screens should read these values rather
/// than hard-coding durations and curves, so the app moves at one pace.
class MashwarMotion {
  const MashwarMotion._();

  /// Small state changes: a chip selecting, a border settling.
  static const Duration fast = Duration(milliseconds: 160);

  /// The default for a screen-level change: a tab swap, a card arriving.
  /// The build-time override exists only so a review harness can slow the
  /// transition enough to photograph it; shipped builds use 220ms.
  static const Duration standard = Duration(
    milliseconds: int.fromEnvironment('MASHWAR_MOTION_MS', defaultValue: 220),
  );

  /// A change the user is meant to notice: a sheet, a map settling.
  static const Duration emphasized = Duration(milliseconds: 320);

  /// Entrances decelerate; exits accelerate. Both are short, so the app feels
  /// responsive rather than animated.
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve emphasizedCurve = Curves.easeOutQuint;

  /// How far a card or page rises as it arrives.
  static const double riseDistance = 10.0;
}
