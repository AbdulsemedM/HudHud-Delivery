import 'package:hudhud_delivery/core/api/api_constants.dart';
import 'package:hudhud_delivery/core/api/api_service.dart';

/// One branch of a store for a delivery address, from
/// `GET /api/customer/stores/{vendor}/branches`: nearest first, whether it is
/// taking orders now, and which one checkout picks when the customer does not
/// choose ([recommended]).
class BranchOption {
  final int id;
  final String name;
  final String? address;
  final double? distanceKm;
  final bool acceptingOrders;
  final String state;
  final String? message;
  final bool recommended;

  const BranchOption({
    required this.id,
    required this.name,
    this.address,
    this.distanceKm,
    required this.acceptingOrders,
    required this.state,
    this.message,
    this.recommended = false,
  });

  factory BranchOption.fromJson(Map<String, dynamic> json) => BranchOption(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name']?.toString() ?? '',
        address: json['address']?.toString(),
        distanceKm: (json['distance_km'] as num?)?.toDouble(),
        acceptingOrders: json['accepting_orders'] == true,
        state: json['state']?.toString() ?? 'open',
        message: json['message']?.toString(),
        recommended: json['recommended'] == true,
      );

  /// The branch checkout should use: the customer's choice while it is still
  /// taking orders, else the recommended one. Null when [options] is empty.
  static BranchOption? pick(List<BranchOption> options, {int? chosenId}) {
    if (options.isEmpty) return null;
    for (final o in options) {
      if (o.id == chosenId && o.acceptingOrders) return o;
    }
    for (final o in options) {
      if (o.recommended) return o;
    }
    // None open: keep the nearest so the store's "closed" reason is shown.
    return options.first;
  }

  /// Throws on a network / server failure; an older API without the
  /// endpoint (404) also throws, and checkout falls back to its own pick.
  static Future<List<BranchOption>> fetch({
    required int vendorId,
    required double latitude,
    required double longitude,
    ApiService? api,
  }) async {
    final response = await (api ?? ApiService.instance).get(
      '${ApiConstants.baseUrl}customer/stores/$vendorId/branches',
      queryParameters: {'latitude': latitude, 'longitude': longitude},
    );
    final data = response.data is Map ? (response.data as Map)['data'] : null;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => BranchOption.fromJson(Map<String, dynamic>.from(e)))
        .where((o) => o.id > 0)
        .toList();
  }
}
