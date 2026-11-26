import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/features/courier/utils/delivery_status.dart';

void main() {
  group('timelineStepState', () {
    test('reads the progress flag from `state`, as the tracking API sends it',
        () {
      expect(
        timelineStepState({'status': 'pending', 'state': 'completed'}),
        TimelineStepState.completed,
      );
      expect(
        timelineStepState({'status': 'at_pickup', 'state': 'current'}),
        TimelineStepState.current,
      );
    });

    test('a delivered order ticks its last step instead of showing it live',
        () {
      expect(
        timelineStepState({'status': 'delivered', 'state': 'current'}),
        TimelineStepState.completed,
      );
    });

    test('older endpoints that put `completed` in `status` still tick', () {
      expect(
        timelineStepState({'event': 'Driver assigned', 'status': 'completed'}),
        TimelineStepState.completed,
      );
    });

    test('an event with no flag is upcoming', () {
      expect(timelineStepState({'event': 'Delivered'}),
          TimelineStepState.upcoming);
      expect(timelineStepState(<String, dynamic>{}),
          TimelineStepState.upcoming);
    });
  });
}
