import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Where a reported position falls on the planned route.
///
/// A phone's GPS is off by 5-30 m on a good day and further between tall
/// buildings, which in a city is the width of a block: drawn as reported,
/// a rider going straight down the main road hops onto the side street
/// beside it. When the reading is close to the route the rider is following,
/// the honest place to draw them is ON that route - which is what every
/// ride-hailing map does.
class RouteSnap {
  const RouteSnap._({
    required this.point,
    required this.segmentIndex,
    required this.distanceMetres,
  });

  /// The closest point on the route.
  final LatLng point;

  /// The route segment [point] lies on: between route[i] and route[i + 1].
  final int segmentIndex;

  /// How far the reported position is from [point].
  final double distanceMetres;

  static const double _earthRadius = 6371000.0;

  /// The closest point on [route] to [position], or null for a route with
  /// fewer than two points.
  static RouteSnap? nearest(List<LatLng> route, LatLng position) {
    if (route.length < 2) return null;

    // Flat projection around [position]: metres east (x) and north (y).
    // Exact enough over a city and far cheaper than spherical geometry
    // for every segment of a long route.
    const metresPerDegLat = _earthRadius * math.pi / 180;
    final metresPerDegLng =
        metresPerDegLat * math.cos(position.latitude * math.pi / 180);
    double x(LatLng p) => (p.longitude - position.longitude) * metresPerDegLng;
    double y(LatLng p) => (p.latitude - position.latitude) * metresPerDegLat;

    RouteSnap? best;
    for (var i = 0; i < route.length - 1; i++) {
      final ax = x(route[i]);
      final ay = y(route[i]);
      final dx = x(route[i + 1]) - ax;
      final dy = y(route[i + 1]) - ay;
      final lengthSquared = dx * dx + dy * dy;
      final t = lengthSquared == 0
          ? 0.0
          : (-(ax * dx + ay * dy) / lengthSquared).clamp(0.0, 1.0);
      final qx = ax + dx * t;
      final qy = ay + dy * t;
      final distance = math.sqrt(qx * qx + qy * qy);
      if (best == null || distance < best.distanceMetres) {
        best = RouteSnap._(
          point: LatLng(
            position.latitude + qy / metresPerDegLat,
            position.longitude + qx / metresPerDegLng,
          ),
          segmentIndex: i,
          distanceMetres: distance,
        );
      }
    }
    return best;
  }

  /// The part of [route] still ahead: from [point] to the end.
  List<LatLng> remainingOf(List<LatLng> route) =>
      [point, ...route.sublist(segmentIndex + 1)];
}
