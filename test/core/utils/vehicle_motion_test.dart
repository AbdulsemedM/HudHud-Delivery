import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/core/utils/vehicle_motion.dart';

/// A TickerProvider the test owns, so these assert on the motion's decisions
/// rather than on a clock.
///
/// Note what that means for the tests below: no frames are pumped, so the
/// marker never advances along a leg. Every test therefore places the marker
/// exactly with `animate: false` before exercising the next move. Writing
/// them any other way measures the position the marker has NOT yet moved
/// from, which is how the first draft of this file managed to test a
/// 111-metre move while claiming to test GPS jitter.
class _TestVsync extends TickerProvider {
  Ticker? ticker;

  @override
  Ticker createTicker(TickerCallback onTick) => ticker = Ticker(onTick);
}

void main() {
  // REQUIRED, and not obviously so: Ticker.start() reaches for
  // SchedulerBinding.instance, which a plain `test()` never initializes -
  // only `testWidgets()` does. Without this line every test that starts a
  // leg throws "Binding has not yet been initialized", while the tests that
  // snap or settle without ticking pass, so the suite looks half-broken
  // rather than unbound. No frames are pumped either way.
  TestWidgetsFlutterBinding.ensureInitialized();

  // Addis Ababa. 0.0001 degrees of latitude is about 11 metres.
  const start = MotionPoint(9.0222, 38.7468);

  late _TestVsync vsync;
  late VehicleMotion motion;
  late int changes;

  setUp(() {
    vsync = _TestVsync();
    changes = 0;
    motion = VehicleMotion(vsync: vsync, onChanged: () => changes++);
  });

  // NOT `tearDown(motion.dispose)`: that evaluates the tear-off when the
  // test is REGISTERED, before `late motion` has been assigned, and the
  // whole file fails to load with "Local 'motion' has not been initialized".
  tearDown(() => motion.dispose());

  /// Put the marker exactly here, with no leg in flight.
  void placeAt(MotionPoint point) => motion.moveTo(point, animate: false);

  /// Run frames until any leg or turn in flight is long finished. Two pumps:
  /// a ticker's first frame is its zero point and moves nothing.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 25));
  }

  /// A test that runs frames. Halts the motion at the end, because
  /// testWidgets fails a test that leaves a ticker scheduled - and its check
  /// runs before tearDown gets the chance to dispose.
  void motionTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      motion.halt();
    });
  }

  group('the first reading', () {
    test('is drawn exactly where it is, with no slide from nowhere', () {
      motion.moveTo(start);

      expect(motion.position, start);
      expect(motion.isMoving, isFalse,
          reason: 'A first fix has nothing to travel from.');
      expect(changes, 1);
    });
  });

  group('an ordinary move', () {
    test('animates rather than jumping', () {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0232, 38.7468)); // ~111m north

      expect(motion.isMoving, isTrue);
      expect(motion.position, start,
          reason: 'Still at the old point until a frame runs.');
    });

    // Frames must run: the turn is animated.
    motionTest('faces the direction of travel', (tester) async {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0232, 38.7468)); // due north
      await settle(tester);
      expect(motion.bearing, closeTo(0, 1));

      placeAt(start);
      motion.moveTo(const MotionPoint(9.0222, 38.7478)); // due east
      await settle(tester);
      expect(motion.bearing, closeTo(90, 1));

      placeAt(start);
      motion.moveTo(const MotionPoint(9.0212, 38.7468)); // due south
      await settle(tester);
      expect(motion.bearing, closeTo(180, 1));
    });

    test('the same position again is not a move', () {
      placeAt(start);
      final before = changes;

      motion.moveTo(start);

      expect(motion.isMoving, isFalse);
      expect(changes, before, reason: 'Nothing changed, so nothing redrew.');
    });
  });

  group('a jump that is not movement', () {
    /// THE ONE THAT MATTERS: sliding the marker across the city at a smooth
    /// crawl states something false about where the driver is.
    test('snaps instead of sliding when the gap is too large', () {
      placeAt(start);

      // ~2.2 km north: a GPS correction, a tunnel, an app restart.
      const far = MotionPoint(9.0422, 38.7468);
      motion.moveTo(far);

      expect(motion.isMoving, isFalse,
          reason: 'We did not watch that journey, so we must not draw it.');
      expect(motion.position, far);
    });

    test('a move just under the threshold still animates', () {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0252, 38.7468)); // ~330m

      expect(motion.isMoving, isTrue);
    });
  });

  group('a vehicle standing still', () {
    /// A parked car's GPS wanders a few metres. Rotating to face each wander
    /// spins the marker on the spot, which reads as a fault in the app.
    test('does not spin on GPS jitter', () {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0232, 38.7468)); // establish north
      final heading = motion.bearing;
      expect(heading, closeTo(0, 1));

      // About 2 metres east of where the marker actually is.
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0222, 38.74682));

      expect(motion.bearing, heading,
          reason: 'Too short a hop to carry a direction.');
    });

    test('but still moves to the jittered position', () {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0222, 38.74682));

      expect(motion.isMoving, isTrue,
          reason: 'The heading is ignored, not the position.');
    });
  });

  group('reduced motion', () {
    /// On a map the position IS the content, so not animating loses nothing:
    /// the marker is simply always correct.
    test('tracks the real position exactly when animation is off', () {
      placeAt(start);
      const next = MotionPoint(9.0232, 38.7468);

      motion.moveTo(next, animate: false);

      expect(motion.isMoving, isFalse);
      expect(motion.position, next);
    });

    test('still faces the right way', () {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0222, 38.7478), animate: false); // east

      expect(motion.bearing, closeTo(90, 1),
          reason: 'A still marker pointing the wrong way is still wrong.');
    });
  });

  group('the leg duration', () {
    /// The server's interval is advisory and has been seen as 0. Finishing
    /// instantly would make the marker hop, which is the bug this exists to
    /// remove.
    test('survives a nonsense interval from the server', () {
      placeAt(start);
      motion.moveTo(
        const MotionPoint(9.0232, 38.7468),
        expectedInterval: Duration.zero,
      );

      expect(motion.isMoving, isTrue);
    });

    test('caps an absurdly long interval', () {
      placeAt(start);
      motion.moveTo(
        const MotionPoint(9.0232, 38.7468),
        expectedInterval: const Duration(minutes: 5),
      );

      expect(motion.isMoving, isTrue);
    });
  });

  group('turning', () {
    /// The arrow must never snap round: a heading change is a turn the
    /// customer watches, and it has to read as one.
    motionTest('turns smoothly instead of snapping', (tester) async {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0222, 38.7478)); // due east

      expect(motion.bearing, 0, reason: 'No frame has run yet.');

      await tester.pump(); // starts the ticker
      await tester.pump(const Duration(milliseconds: 50));
      expect(motion.bearing, greaterThan(5));
      expect(motion.bearing, lessThan(85),
          reason: 'Partway round after one short frame, not already there.');

      await tester.pump(const Duration(milliseconds: 400));
      expect(motion.bearing, closeTo(90, 1),
          reason: 'A turn is done within ~300ms.');
    });

    /// 350 degrees to 10 is a 20-degree turn. Going the long way round spins
    /// the marker through south, which looks like a U-turn.
    motionTest('takes the shortest way round', (tester) async {
      motion.moveTo(start, heading: 350); // first fix, facing NNW
      expect(motion.bearing, 350);

      // ~111m at a bearing of about 10 degrees (NNE).
      motion.moveTo(const MotionPoint(9.0232, 38.74699));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final b = motion.bearing;
        expect(b >= 349 || b <= 11, isTrue,
            reason: 'Bearing $b is the long way round.');
      }
    });

    motionTest('a device heading is used only before the marker has moved',
        (tester) async {
      motion.moveTo(start, heading: 270);
      expect(motion.bearing, 270, reason: 'First fix: face the device heading.');

      // Moving due north; a stale device heading must not override travel.
      motion.moveTo(const MotionPoint(9.0232, 38.7468), heading: 180);
      await settle(tester);
      expect(motion.bearing, closeTo(0, 1));
    });

    motionTest('a stopped marker finishes its turn', (tester) async {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0222, 38.7478)); // east
      motion.halt();

      expect(motion.bearing, closeTo(90, 1),
          reason: 'Halting must not freeze the arrow pointing half-way.');
    });
  });

  group('a new reading mid-leg', () {
    /// THE BUG THIS FILE ONCE HAD: the leg's clock was the ticker's, which
    /// kept running across legs, so a fix arriving mid-leg started the next
    /// leg already part-way done - and the marker jumped forward.
    motionTest('carries on from where the marker is drawn, without a jump',
        (tester) async {
      placeAt(start);
      motion.moveTo(
        const MotionPoint(9.0242, 38.7468), // ~222m north
        expectedInterval: const Duration(seconds: 2),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // half way
      final drawn = motion.position!;

      motion.moveTo(
        const MotionPoint(9.0242, 38.7478), // turn east
        expectedInterval: const Duration(seconds: 2),
      );
      await tester.pump(const Duration(milliseconds: 16));

      final next = motion.position!;
      expect((next.latitude - drawn.latitude).abs(), lessThan(0.00005),
          reason: 'One frame later the marker is still next to where it was '
              '(0.00005 degrees is ~5m), not leapt along the new leg.');
      expect((next.longitude - drawn.longitude).abs(), lessThan(0.00005));

      await tester.pump(const Duration(seconds: 3));
      expect(motion.position, const MotionPoint(9.0242, 38.7478));
    });

    motionTest('the same target again does not restart the leg',
        (tester) async {
      placeAt(start);
      const target = MotionPoint(9.0232, 38.7468);
      motion.moveTo(target, expectedInterval: const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // A poll with no new fix repeats the last position.
      motion.moveTo(target, expectedInterval: const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 1100));

      expect(motion.position, target,
          reason: 'Arrives on the original schedule, not 2s later.');
      expect(motion.isMoving, isFalse);
    });
  });

  group('listening', () {
    /// The screens listen from just the map, so a moving marker rebuilds the
    /// map - not the page around it.
    motionTest('notifies listeners every frame it moves', (tester) async {
      var heard = 0;
      motion.addListener(() => heard++);
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0232, 38.7468),
          expectedInterval: const Duration(seconds: 1));
      final before = heard;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      expect(heard, greaterThan(before));
    });
  });

  group('halting', () {
    test('stops moving and holds the last position', () {
      placeAt(start);
      motion.moveTo(const MotionPoint(9.0232, 38.7468));

      motion.halt();

      expect(motion.isMoving, isFalse);
      expect(motion.position, start);
    });

    test('can be halted twice without complaint', () {
      placeAt(start);
      motion.halt();
      motion.halt();

      expect(motion.isMoving, isFalse);
    });
  });
}
