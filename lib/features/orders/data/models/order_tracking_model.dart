import 'package:equatable/equatable.dart';

class OrderTrackingModel extends Equatable {
  final String orderStatus;
  final String? currentLocation;
  final List<OrderTrackingHistoryItem> trackingHistory;
  final String? estimatedTime;

  /// Minutes until the rider reaches the customer (`estimated_time.eta_minutes`).
  final int? etaMinutes;

  /// The rider's last position (`driver_position`); null before a rider is
  /// assigned or has a location fix.
  final double? driverLatitude;
  final double? driverLongitude;
  final DateTime? driverUpdatedAt;

  /// The rider tapped "I'm at the customer" (`arrivals.arrived_dropoff`).
  final bool riderArrived;

  bool get hasDriverPosition => driverLatitude != null && driverLongitude != null;

  const OrderTrackingModel({
    required this.orderStatus,
    this.currentLocation,
    this.trackingHistory = const [],
    this.estimatedTime,
    this.etaMinutes,
    this.driverLatitude,
    this.driverLongitude,
    this.driverUpdatedAt,
    this.riderArrived = false,
  });

  factory OrderTrackingModel.fromJson(Map<String, dynamic> json) {
    final history = json['tracking_history'] as List<dynamic>? ?? [];
    // estimated_time is an object ({eta_minutes, distance_km, ...}); its
    // toString() used to be shown to the customer as-is.
    final eta = json['estimated_time'];
    final etaMinutes =
        eta is Map ? (eta['eta_minutes'] as num?)?.round() : null;
    final position = json['driver_position'];
    final arrivals = json['arrivals'];
    return OrderTrackingModel(
      orderStatus: json['order_status']?.toString() ?? 'pending',
      // A Location row (a map) is not an address to show.
      currentLocation: json['current_location'] is String
          ? json['current_location'] as String
          : null,
      etaMinutes: etaMinutes,
      driverLatitude: position is Map
          ? (position['latitude'] as num?)?.toDouble()
          : null,
      driverLongitude: position is Map
          ? (position['longitude'] as num?)?.toDouble()
          : null,
      driverUpdatedAt: position is Map && position['updated_at'] != null
          ? DateTime.tryParse(position['updated_at'].toString())
          : null,
      riderArrived: arrivals is Map && arrivals['arrived_dropoff'] != null,
      trackingHistory: history
          .map((e) => OrderTrackingHistoryItem.fromJson(
              e is Map<String, dynamic>
                  ? e
                  : (e is String ? {'status': e} : <String, dynamic>{})))
          .toList(),
      estimatedTime: etaMinutes != null
          ? 'About $etaMinutes min'
          : (eta is String && eta.isNotEmpty ? eta : null),
    );
  }

  @override
  List<Object?> get props => [
        orderStatus,
        currentLocation,
        trackingHistory,
        estimatedTime,
        etaMinutes,
        driverLatitude,
        driverLongitude,
        driverUpdatedAt,
        riderArrived,
      ];
}

class OrderTrackingHistoryItem extends Equatable {
  final String? status;
  final String? location;
  final DateTime? timestamp;
  final String? description;

  const OrderTrackingHistoryItem({
    this.status,
    this.location,
    this.timestamp,
    this.description,
  });

  factory OrderTrackingHistoryItem.fromJson(Map<String, dynamic> json) {
    return OrderTrackingHistoryItem(
      status: json['status']?.toString(),
      location: json['location']?.toString(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
      description: json['description']?.toString(),
    );
  }

  @override
  List<Object?> get props => [status, location, timestamp, description];
}
