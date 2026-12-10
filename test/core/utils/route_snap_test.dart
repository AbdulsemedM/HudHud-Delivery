import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/core/utils/route_snap.dart';
import 'package:latlong2/latlong.dart';

void main() {
  // An east-west main road in Addis, about 1.1 km long, then a turn north.
  const west = LatLng(9.0300, 38.7400);
  const east = LatLng(9.0300, 38.7500);
  const north = LatLng(9.0400, 38.7500);
  final route = [west, east, north];

  // 0.0003 deg of latitude is about 33 m.
  test('a reading beside the road lands on the road', () {
    final snap = RouteSnap.nearest(route, const LatLng(9.0303, 38.7450))!;

    expect(snap.segmentIndex, 0);
    expect(snap.point.latitude, closeTo(9.0300, 1e-7));
    expect(snap.point.longitude, closeTo(38.7450, 1e-7));
    expect(snap.distanceMetres, closeTo(33.4, 0.5));
  });

  test('picks the nearest segment, after the turn', () {
    final snap = RouteSnap.nearest(route, const LatLng(9.0350, 38.7502))!;

    expect(snap.segmentIndex, 1);
    expect(snap.point.longitude, closeTo(38.7500, 1e-7));
    expect(snap.point.latitude, closeTo(9.0350, 1e-7));
  });

  test('past the end of the route clamps to the end', () {
    final snap = RouteSnap.nearest(route, const LatLng(9.0450, 38.7500))!;

    expect(snap.point.latitude, closeTo(9.0400, 1e-7));
    expect(snap.distanceMetres, closeTo(556, 1));
  });

  test('the remaining route starts at the rider', () {
    final snap = RouteSnap.nearest(route, const LatLng(9.0300, 38.7450))!;

    final remaining = snap.remainingOf(route);
    expect(remaining.length, 3);
    expect(remaining.first.longitude, closeTo(38.7450, 1e-7));
    expect(remaining[1], east);
    expect(remaining.last, north);
  });

  test('no route, no snap', () {
    expect(RouteSnap.nearest(const [west], west), isNull);
    expect(RouteSnap.nearest(const [], west), isNull);
  });
}
