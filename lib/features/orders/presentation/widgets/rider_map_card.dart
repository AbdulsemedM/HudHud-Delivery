import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

import '../../../../core/utils/heading_marker_icon.dart';
import '../../../../core/utils/vehicle_motion.dart';
import '../../data/models/order_tracking_model.dart';

/// Food delivery review, phase 3: where the rider is now. Refreshed with the
/// order screen's poll; shows "Your rider is here" once they tap arrived.
///
/// The rider glides between polls and faces the way they are riding (see
/// VehicleMotion), and the camera rides along so they stay centred. That is
/// why this is a full map and not lite mode: a lite map is a still image,
/// and can only teleport.
class RiderMapCard extends StatefulWidget {
  const RiderMapCard({super.key, required this.tracking});

  final OrderTrackingModel tracking;

  /// Matches the order screen's poll, so each leg of travel ends as the next
  /// position arrives.
  static const Duration pollInterval = Duration(seconds: 12);

  @override
  State<RiderMapCard> createState() => _RiderMapCardState();
}

class _RiderMapCardState extends State<RiderMapCard>
    with SingleTickerProviderStateMixin {
  late final VehicleMotion _motion;
  gmaps.GoogleMapController? _controller;
  gmaps.BitmapDescriptor? _icon;

  @override
  void initState() {
    super.initState();
    _motion = VehicleMotion(vsync: this)..addListener(_follow);
    _motion.moveTo(_riderPoint(widget.tracking));
    HeadingMarkerIcon.load().then((icon) {
      if (mounted) setState(() => _icon = icon);
    });
  }

  @override
  void didUpdateWidget(RiderMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _riderPoint(widget.tracking);
    if (next != _riderPoint(oldWidget.tracking)) {
      final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      _motion.moveTo(
        next,
        expectedInterval: RiderMapCard.pollInterval,
        animate: !reduced,
      );
    }
  }

  @override
  void dispose() {
    _motion
      ..removeListener(_follow)
      ..dispose();
    super.dispose();
  }

  static MotionPoint _riderPoint(OrderTrackingModel t) =>
      MotionPoint(t.driverLatitude!, t.driverLongitude!);

  /// Keep the rider centred. moveCamera, not animateCamera: the marker is
  /// already moving smoothly frame by frame, and the camera should follow
  /// it exactly rather than run its own, differently-timed animation.
  void _follow() {
    final at = _motion.position;
    final controller = _controller;
    if (at == null || controller == null) return;
    controller.moveCamera(
      gmaps.CameraUpdate.newLatLng(gmaps.LatLng(at.latitude, at.longitude)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tracking = widget.tracking;
    final title = tracking.riderArrived
        ? 'Your rider is here'
        : (tracking.etaMinutes != null
            ? 'Rider arriving in about ${tracking.etaMinutes} min'
            : 'Your rider');
    final start = _motion.position ?? _riderPoint(tracking);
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
            child: ListenableBuilder(
              // Only the map rebuilds as the rider moves.
              listenable: _motion,
              builder: (context, _) {
                final at = _motion.position ?? start;
                return gmaps.GoogleMap(
                  initialCameraPosition: gmaps.CameraPosition(
                    target: gmaps.LatLng(start.latitude, start.longitude),
                    zoom: 15,
                  ),
                  markers: {
                    gmaps.Marker(
                      markerId: const gmaps.MarkerId('rider'),
                      position: gmaps.LatLng(at.latitude, at.longitude),
                      rotation: _motion.bearing,
                      anchor: const Offset(0.5, 0.5),
                      flat: true,
                      icon: _icon ??
                          gmaps.BitmapDescriptor.defaultMarkerWithHue(
                            gmaps.BitmapDescriptor.hueOrange,
                          ),
                    ),
                  },
                  onMapCreated: (controller) {
                    _controller = controller;
                    _follow();
                  },
                  // A glance, not a map to explore - and it sits in a
                  // scrolling page, so it must not swallow the scroll.
                  scrollGesturesEnabled: false,
                  zoomGesturesEnabled: false,
                  rotateGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  mapToolbarEnabled: false,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
