import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

import '../../data/models/order_tracking_model.dart';

/// Food delivery review, phase 3: where the rider is now. Refreshed with the
/// order screen's poll; shows "Your rider is here" once they tap arrived.
class RiderMapCard extends StatelessWidget {
  const RiderMapCard({super.key, required this.tracking});

  final OrderTrackingModel tracking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rider = gmaps.LatLng(tracking.driverLatitude!, tracking.driverLongitude!);
    final title = tracking.riderArrived
        ? 'Your rider is here'
        : (tracking.etaMinutes != null
            ? 'Rider arriving in about ${tracking.etaMinutes} min'
            : 'Your rider');
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(
              title,
              key: const ValueKey('rider-map-title'),
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(
            height: 180,
            child: gmaps.GoogleMap(
              // The camera follows the rider on every poll.
              key: ValueKey('${rider.latitude},${rider.longitude}'),
              initialCameraPosition: gmaps.CameraPosition(target: rider, zoom: 15),
              markers: {
                gmaps.Marker(
                  markerId: const gmaps.MarkerId('rider'),
                  position: rider,
                  icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                    gmaps.BitmapDescriptor.hueOrange,
                  ),
                ),
              },
              liteModeEnabled: true,
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
            ),
          ),
        ],
      ),
    );
  }
}
