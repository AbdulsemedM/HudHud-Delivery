import 'package:hudhud_delivery/features/courier/utils/delivery_notification.dart';
import 'package:hudhud_delivery/l10n/app_localizations.dart';

/// Resolves the display/lifecycle status for a delivery payload.
///
/// Prefers [status] (primary after cancel handoff). Uses [current_status] only
/// as a compatibility fallback when [status] is missing.
String? resolveDeliveryStatus(Map<String, dynamic>? delivery) {
  if (delivery == null) return null;
  final primary = delivery['status']?.toString().trim();
  if (primary != null && primary.isNotEmpty) return primary;
  final current = delivery['current_status']?.toString().trim();
  if (current != null && current.isNotEmpty) return current;
  return null;
}

/// Same as [resolveDeliveryStatus] with a non-null display fallback.
String resolveDeliveryStatusLabel(
  Map<String, dynamic>? delivery, {
  String fallback = '—',
}) {
  return resolveDeliveryStatus(delivery) ?? fallback;
}

/// Tracking-screen header for a delivery status.
///
/// Uses the lifecycle rank rather than substring matches: `pickup_assigned`
/// contains "pickup" but means the courier is still on the way, and
/// `cancelled` used to fall through to "Courier is coming".
String trackingHeadline(AppLocalizations l10n, String raw) {
  final status = normalizeDeliveryStatus(raw);
  if (status == 'cancelled' ||
      status == 'canceled' ||
      status == 'failed' ||
      status == 'returned') {
    return l10n.trackingStatusCancelled;
  }
  if (status == 'delivered' || status == 'done') {
    return l10n.trackingStatusDone;
  }
  if (status == 'at_pickup' || status == 'at_dropoff') {
    return l10n.trackingStatusArrived;
  }
  final rank = deliveryStatusRank(status);
  if (status == 'picked_up' || rank >= deliveryStatusRank('en_route_dropoff')) {
    return l10n.trackingStatusDelivering;
  }
  if (rank >= deliveryStatusRank('pickup_assigned')) {
    return l10n.trackingStatusOnTheWay;
  }
  if (isDeliverySearchingForDriver(status)) {
    return l10n.trackingStatusSearching;
  }
  return l10n.trackingStatusOnTheWay;
}

/// How a step in the "Tracking Order" timeline should be drawn.
enum TimelineStepState { completed, current, upcoming }

/// Reads one timeline event from the tracking API.
///
/// The customer tracking endpoint sends the progress flag as `state`
/// (`completed` / `current`) and uses `status` for the delivery status the
/// event stands for (`pending`, `delivered`, ...). The screen used to read
/// `status == 'completed'`, which never matched, so no finished step was
/// ticked. Older endpoints still put `completed` in `status`, so that is
/// kept as a fallback.
///
/// A delivered order's last event arrives as `current`; it is finished, so it
/// is ticked like the steps before it rather than shown as in progress.
TimelineStepState timelineStepState(Map<String, dynamic> event) {
  final flag = (event['state'] ?? event['status'])?.toString().toLowerCase();
  if (flag == 'completed') return TimelineStepState.completed;
  if (flag == 'current') {
    final status = normalizeDeliveryStatus(event['status']?.toString());
    return status == 'delivered' || status == 'done'
        ? TimelineStepState.completed
        : TimelineStepState.current;
  }
  return TimelineStepState.upcoming;
}
