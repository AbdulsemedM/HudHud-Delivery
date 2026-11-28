import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/features/orders/data/models/order_tracking_model.dart';

/// Food delivery review, phase 3: the tracking screen showed the raw ETA
/// object ("{distance_km: 1.5, eta_minutes: 3, ...}") and never the rider.
void main() {
  test('reads the ETA minutes, the rider position and the arrival', () {
    final t = OrderTrackingModel.fromJson(const {
      'order_status': 'in_transit',
      'current_location': {'latitude': '9.00000000', 'longitude': '38.70000000'},
      'tracking_history': [],
      'estimated_time': {'distance_km': 7.23, 'eta_minutes': 17},
      'driver_position': {
        'latitude': 9.0,
        'longitude': 38.7,
        'updated_at': '2026-11-28T10:00:00Z',
      },
      'arrivals': {'arrived_dropoff': '2026-11-28T10:20:00Z'},
    });

    expect(t.etaMinutes, 17);
    expect(t.estimatedTime, 'About 17 min');
    expect(t.hasDriverPosition, isTrue);
    expect(t.driverLatitude, 9.0);
    expect(t.riderArrived, isTrue);
    // A Location row is not an address.
    expect(t.currentLocation, isNull);
  });

  test('an older API: no rider, string ETA kept, empty arrivals list', () {
    final t = OrderTrackingModel.fromJson(const {
      'order_status': 'preparing',
      'estimated_time': '20 min',
      'arrivals': [],
    });

    expect(t.hasDriverPosition, isFalse);
    expect(t.estimatedTime, '20 min');
    expect(t.riderArrived, isFalse);
  });
}
