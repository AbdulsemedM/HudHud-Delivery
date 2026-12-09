import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// A point, belonging to no map package.
///
/// This class deliberately does NOT use google_maps_flutter's LatLng or
/// latlong2's. Both are in these apps already, under the same name, and the
/// screens mix them: the tracking screen's unqualified `LatLng` is latlong2
/// while its markers take the Google one. A motion helper that picked either
/// would compile against half its callers - which is exactly how the first
/// version of this file failed analysis.
///
/// Callers convert at the boundary, where the type they want is obvious.
class MotionPoint {
  const MotionPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is MotionPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'MotionPoint($latitude, $longitude)';
}

/// Moves the driver's marker between the positions we are told about, and
/// turns it to face the way it is going.
///
/// The driver's location arrives by poll, roughly every seven seconds. Drawn
/// straight onto the map it teleports: the car sits still, vanishes, and
/// reappears a street away. A customer watching it cannot tell whether the
/// driver is moving, stopped, or whether tracking has failed - which is the
/// one question the screen exists to answer.
///
/// DELIBERATELY IDENTICAL (below this paragraph) to the copy in the driver
/// app. The two apps are separate repositories with no shared package, so
/// this is duplicated rather than imported - and the one thing worse than two
/// copies is two copies that have quietly diverged. Change both, or neither.
///
/// SIX DECISIONS WORTH THE WORDS:
///
/// 1. POSITION IS LINEAR, NOT EASED. Every instinct says ease-in-out, and it
///    is wrong here. A car at constant speed would appear to accelerate away
///    from each point and brake into the next, seven seconds apart, forever.
///    The motion is continuous, so the interpolation is linear and the only
///    honest reading of "moving steadily" survives.
///
/// 2. A LEG LASTS AS LONG AS THE GAP BETWEEN FIXES. Finish early and the
///    marker stops dead and waits, which reads as the driver pulling over.
///    Finish late and it falls further and further behind. The caller passes
///    the interval when it knows it (the server's poll interval); when it
///    does not (a GPS stream), the interval is measured from the fixes
///    themselves.
///
/// 3. A NEW FIX RETARGETS FROM WHERE THE MARKER IS DRAWN, never from where
///    the last fix was. Mid-leg, the marker simply bends towards the new
///    point; nothing jumps.
///
/// 4. A BIG JUMP IS NOT MOVEMENT. GPS corrects itself, a phone reconnects
///    after a tunnel, a driver's app restarts. Sliding the marker two
///    kilometres across the city at a smooth crawl states something false
///    about where the driver is. Past [_snapMetres] the marker snaps, which
///    is honest: we do not know how they got there.
///
/// 5. THE MARKER FACES ITS ON-SCREEN TRAVEL. The heading is the bearing from
///    where the marker is drawn to where it is going, so the arrow always
///    points along the line it is visibly moving on. A stationary vehicle's
///    GPS wanders a few metres at random, and turning to face each wander
///    spins the car on the spot, so below [_bearingMetres] the heading is
///    left alone: a stopped driver keeps facing the way they arrived.
///
/// 6. TURNS ARE DAMPED, ALONG THE SHORTEST ARC. A new heading is chased with
///    exponential damping - time constant [_turnTau], so ~95% of any turn is
///    done in 300ms. Damping, not a fixed-length tween, because headings
///    arrive mid-turn: a damped value retargets from wherever it is with no
///    restart and no kink. Shortest arc, because 350° to 10° is a 20° turn,
///    not a 340° pirouette.
///
/// Reduced motion is handled by the caller, which passes [animate] false:
/// the marker then tracks the real position and heading exactly. Nothing is
/// lost by that, because on a map the position IS the content - the
/// animation only ever existed to make the gaps between readings legible.
///
/// Listen to it (it is a [ChangeNotifier]) from just the map, so only the map
/// rebuilds each frame rather than the whole screen around it.
class VehicleMotion extends ChangeNotifier {
  VehicleMotion({required TickerProvider vsync, this.onChanged}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Optional per-frame callback, for callers that rebuild with setState.
  /// Prefer listening to this object from the map widget instead.
  final VoidCallback? onChanged;

  /// Further than this between two readings and we snap instead of sliding.
  /// Roughly a city block at the low end of what a GPS jump looks like.
  static const double _snapMetres = 400;

  /// Shorter than this and the bearing is noise, not a direction.
  static const double _bearingMetres = 8;

  /// Guard rails on how long one leg may take. The server's poll interval is
  /// advisory and has been seen as 0.
  static const Duration _minLeg = Duration(milliseconds: 600);
  static const Duration _maxLeg = Duration(seconds: 20);
  static const Duration _defaultLeg = Duration(seconds: 7);

  /// Turn damping time constant. 3τ = 300ms to finish ~95% of a turn - the
  /// top of the budget for on-screen UI movement, and quick enough that the
  /// arrow is never visibly pointing off its line.
  static const Duration _turnTau = Duration(milliseconds: 100);

  /// Closer than this to the target heading and the turn is done.
  static const double _turnSettledDegrees = 0.1;

  /// How much one new gap between fixes moves the measured cadence. Low
  /// enough that one late fix does not stretch the next leg, high enough to
  /// follow a real change (the rider stops, the stream slows).
  static const double _cadenceWeight = 0.3;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  MotionPoint? _from;
  MotionPoint? _to;
  Duration _legDuration = _defaultLeg;
  Duration _legElapsed = Duration.zero;

  MotionPoint? _current;

  double _bearing = 0;
  double? _targetBearing;

  final Stopwatch _sinceLastFix = Stopwatch();
  Duration? _measuredCadence;

  bool _disposed = false;

  /// Where to draw the marker right now.
  MotionPoint? get position => _current;

  /// Which way to point the marker right now, degrees clockwise from north -
  /// what Marker.rotation wants.
  double get bearing => _bearing;

  bool get isMoving => _ticker.isActive;

  /// A new reading.
  ///
  /// [expectedInterval] is how long until the next one is expected; leave it
  /// out to have it measured from the fixes. [heading] is the device's own
  /// heading, if the source has one - used only where the marker has not
  /// shown which way it is facing yet (the first fix, or after a jump).
  void moveTo(
    MotionPoint target, {
    Duration? expectedInterval,
    double? heading,
    bool animate = true,
  }) {
    if (_disposed) return;
    _measureCadence();

    final previous = _current;

    if (previous == null) {
      // First fix: be exactly where we are told.
      _faceHeading(heading);
      _settleAt(target);
      return;
    }

    // The same point again (a driver parked, a poll with no new fix). If a
    // leg is already heading there, let it finish at its own pace rather
    // than restart it and slow the arrival down.
    if (_samePlace(_to ?? previous, target)) return;

    final distance = _metresBetween(previous, target);

    if (!animate) {
      // Reduced motion: the true position and heading, with no travel.
      if (distance >= _bearingMetres) {
        _setTargetBearing(_bearingBetween(previous, target), immediate: true);
      }
      _settleAt(target);
      return;
    }

    if (distance > _snapMetres) {
      // Not a journey we watched. Say where they are, not how they got
      // there - and do not invent a heading from the jump.
      _faceHeading(heading);
      _settleAt(target);
      return;
    }

    if (distance >= _bearingMetres) {
      _setTargetBearing(_bearingBetween(previous, target));
    }

    _from = previous;
    _to = target;
    _legElapsed = Duration.zero;
    _legDuration =
        _clampLeg(expectedInterval ?? _measuredCadence ?? _defaultLeg);
    _ensureTicking();
  }

  /// Stop moving and hold the last position, facing where it was heading.
  /// For a delivery that has ended, or a screen that is no longer visible.
  void halt() {
    if (_ticker.isActive) _ticker.stop();
    _from = null;
    _to = null;
    final target = _targetBearing;
    if (target != null && target != _bearing) {
      _bearing = target;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    // A screen can be closed mid-leg. Ticker.dispose() asserts the ticker is
    // not active, so stopping first is what makes closing the map during a
    // move survive debug builds.
    if (_ticker.isActive) _ticker.stop(canceled: true);
    _ticker.dispose();
    super.dispose();
  }

  // ── internals ──────────────────────────────────────────────────────────

  void _measureCadence() {
    if (_sinceLastFix.isRunning) {
      final gap = _sinceLastFix.elapsed;
      // A gap longer than the longest leg is a pause (stopped at a light,
      // app backgrounded), not the rhythm of the feed. Counting it would
      // make the next leg crawl.
      if (gap >= _minLeg && gap <= _maxLeg) {
        final previous = _measuredCadence;
        _measuredCadence = previous == null
            ? gap
            : Duration(
                microseconds: (previous.inMicroseconds * (1 - _cadenceWeight) +
                        gap.inMicroseconds * _cadenceWeight)
                    .round(),
              );
      }
    }
    _sinceLastFix
      ..reset()
      ..start();
  }

  void _faceHeading(double? heading) {
    if (heading == null || heading.isNaN || heading < 0) return;
    _setTargetBearing(heading % 360, immediate: true);
  }

  void _setTargetBearing(double degrees, {bool immediate = false}) {
    _targetBearing = degrees;
    if (immediate) {
      _bearing = degrees;
    } else if (_bearing != degrees) {
      _ensureTicking();
    }
  }

  void _settleAt(MotionPoint target) {
    _from = null;
    _to = null;
    _current = target;
    if (_turnPending) {
      _ensureTicking();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    _notify();
  }

  bool get _turnPending {
    final target = _targetBearing;
    return target != null && target != _bearing;
  }

  void _ensureTicking() {
    if (_ticker.isActive || _disposed) return;
    _lastTick = Duration.zero;
    _ticker.start();
  }

  Duration _clampLeg(Duration proposed) {
    if (proposed < _minLeg) return _minLeg;
    if (proposed > _maxLeg) return _maxLeg;
    return proposed;
  }

  void _tick(Duration elapsed) {
    final dt = elapsed - _lastTick;
    _lastTick = elapsed;

    var stillMoving = false;

    final from = _from;
    final to = _to;
    if (from != null && to != null) {
      _legElapsed += dt;
      final t = _legDuration.inMicroseconds == 0
          ? 1.0
          : (_legElapsed.inMicroseconds / _legDuration.inMicroseconds)
              .clamp(0.0, 1.0);

      if (t >= 1.0) {
        _current = to;
        _from = null;
        _to = null;
      } else {
        // Linear. See decision 1; easing here would invent acceleration the
        // vehicle does not have.
        _current = MotionPoint(
          from.latitude + (to.latitude - from.latitude) * t,
          from.longitude + (to.longitude - from.longitude) * t,
        );
        stillMoving = true;
      }
    }

    final target = _targetBearing;
    if (target != null && target != _bearing) {
      final remaining = _shortestTurn(_bearing, target);
      if (remaining.abs() <= _turnSettledDegrees) {
        _bearing = target;
      } else {
        // Frame-rate independent: the same turn takes the same time at 30,
        // 60 or 120 fps, and a dropped frame catches up instead of lagging.
        final seconds = dt.inMicroseconds / Duration.microsecondsPerSecond;
        final tauSeconds =
            _turnTau.inMicroseconds / Duration.microsecondsPerSecond;
        final k = 1 - math.exp(-seconds / tauSeconds);
        _bearing = (_bearing + remaining * k) % 360;
        stillMoving = true;
      }
    }

    if (!stillMoving) _ticker.stop();
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
    onChanged?.call();
  }

  /// Signed degrees to turn from [from] to [to], in (-180, 180].
  static double _shortestTurn(double from, double to) {
    final d = (to - from) % 360;
    return d > 180 ? d - 360 : d;
  }

  static bool _samePlace(MotionPoint a, MotionPoint b) =>
      (a.latitude - b.latitude).abs() < 1e-7 &&
      (a.longitude - b.longitude).abs() < 1e-7;

  /// Great-circle distance in metres. Short legs, so the earth is a sphere.
  static double _metresBetween(MotionPoint a, MotionPoint b) {
    const earthRadius = 6371000.0;
    final dLat = _radians(b.latitude - a.latitude);
    final dLng = _radians(b.longitude - a.longitude);
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_radians(a.latitude)) *
            math.cos(_radians(b.latitude)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);

    return 2 * earthRadius * math.asin(math.min(1.0, math.sqrt(h)));
  }

  /// Degrees clockwise from north, which is what Marker.rotation wants.
  static double _bearingBetween(MotionPoint from, MotionPoint to) {
    final lat1 = _radians(from.latitude);
    final lat2 = _radians(to.latitude);
    final dLng = _radians(to.longitude - from.longitude);

    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);

    return (_degrees(math.atan2(y, x)) + 360) % 360;
  }

  static double _radians(double degrees) => degrees * math.pi / 180.0;

  static double _degrees(double radians) => radians * 180.0 / math.pi;
}
