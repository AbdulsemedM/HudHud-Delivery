import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/features/payment/utils/qpay_how_to_pay.dart';

void main() {
  group('QR payment instructions', () {
    test('tell the customer they can pay from the gallery', () {
      // The load-bearing step. When the QR is on the SAME phone the customer
      // banks from, they cannot scan their own screen. Without this line they
      // conclude the code is broken and abandon the order -- after they have
      // already decided to buy. If this wording is ever reworded away, the
      // button that saves the QR loses its reason to exist.
      final joined = kQPayHowToPaySteps.join(' ').toLowerCase();

      expect(joined, contains('gallery'));
      expect(
        joined.contains('pay from gallery') || joined.contains('from gallery'),
        isTrue,
        reason: 'the instructions must name the gallery route explicitly, not '
            'merely mention scanning',
      );
    });

    test('tell the customer to save the code before leaving the screen', () {
      expect(kQPayHowToPaySteps.first.toLowerCase(), contains('save'));
    });

    test('name banks a customer in Ethiopia actually holds an account with',
        () {
      final joined = kQPayHowToPaySteps.join(' ');

      // "any bank" is true and useless to someone deciding whether their own
      // bank will work. Naming real ones answers that before they ask.
      for (final bank in ['CBE', 'Telebirr', 'Awash', 'Dashen']) {
        expect(joined, contains(bank));
      }
    });

    test('say the screen updates itself, so nobody taps away waiting', () {
      final joined = kQPayHowToPaySteps.join(' ').toLowerCase();
      expect(joined, contains('updates'));
    });

    test('stay short enough to read on a phone', () {
      expect(kQPayHowToPaySteps, hasLength(4));
      for (final step in kQPayHowToPaySteps) {
        expect(
          step.length,
          lessThanOrEqualTo(110),
          reason: 'a step this long is a paragraph, and gets skipped: "$step"',
        );
      }
    });
  });
}
